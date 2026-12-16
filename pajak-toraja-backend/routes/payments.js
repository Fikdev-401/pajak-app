const crypto = require('crypto');
const express = require('express');
const prisma = require('../db');
const { protect } = require('../middleware/authMiddleware');
const { createTransaction, getTransaction, isPaidStatus, QrisGateError } = require('../lib/qrisgate');
const { markReferencePaid } = require('../lib/paymentSync');

const router = express.Router();

const PAYMENT_METHODS = new Set(['QRIS', 'BANK_TRANSFER', 'ANY']);

function handleError(res, error, context) {
    if (error instanceof QrisGateError) {
        return res.status(error.status >= 400 && error.status < 600 ? error.status : 502).json({
            status: false,
            message: error.message,
            code: error.status,
        });
    }
    console.error(`[payments] ${context}:`, error);
    return res.status(500).json({ status: false, message: 'Gagal memproses pembayaran.' });
}

function isAdmin(user) {
    const role = String(user && user.role).toUpperCase();
    return role === 'ADMIN' || role === 'SUPER_ADMIN';
}

function canAccessTransaksi(user, transaksi) {
    return isAdmin(user) || (transaksi && transaksi.petugasId === user.id);
}

function sessionResponse(payment, extra = {}) {
    return {
        externalOrderId: payment.externalOrderId,
        provider: payment.provider,
        transactionId: payment.transactionId,
        status: payment.status,
        paymentMethod: payment.paymentMethod,
        baseAmount: payment.baseAmount,
        uniqueCode: payment.uniqueCode,
        totalAmount: payment.totalAmount,
        qrString: payment.qrString,
        checkoutUrl: payment.checkoutUrl,
        expiresAt: payment.expiresAt,
        paidAt: payment.paidAt,
        ...extra,
    };
}

/**
 * Membuat satu sesi pembayaran QRISGate untuk sebuah referensi.
 * Nominal wajib berasal dari database, tidak pernah dari client.
 * Satu transaksi boleh punya beberapa sesi (instruksi QRIS kedaluwarsa ±15 menit).
 */
async function createSession({
    referenceType,
    referenceId,
    externalOrderId,
    baseAmount,
    customerName,
    paymentMethod,
    bankCode,
}) {
    const payment = await prisma.payment.create({
        data: {
            externalOrderId,
            referenceType,
            referenceId,
            baseAmount,
            paymentMethod,
            status: 'CREATING',
        },
    });

    try {
        const trx = await createTransaction({
            externalOrderId,
            amount: baseAmount,
            customerName: customerName || 'Pelanggan',
            paymentMethod,
            bankCode,
        });

        return prisma.payment.update({
            where: { id: payment.id },
            data: {
                transactionId: trx.transaction_id,
                uniqueCode: trx.unique_code,
                totalAmount: trx.total_amount,
                qrString: trx.qr_string,
                checkoutUrl: trx.checkout_url,
                expiresAt: trx.expires_at ? new Date(trx.expires_at) : null,
                status: 'PENDING',
            },
        });
    } catch (error) {
        await prisma.payment.update({
            where: { id: payment.id },
            data: { status: 'FAILED', lastError: String(error.message).slice(0, 1000) },
        }).catch(() => {});
        throw error;
    }
}

/**
 * Menyegarkan status pembayaran PENDING dari gateway (fallback bila webhook gagal masuk).
 */
async function syncPaymentFromGateway(payment) {
    if (payment.status !== 'PENDING' || !payment.transactionId) return payment;

    try {
        const remote = await getTransaction(payment.transactionId);

        if (isPaidStatus(remote)) {
            const reportedTotal = Number(remote.total_amount);
            if (
                payment.totalAmount !== null &&
                Number.isFinite(reportedTotal) &&
                reportedTotal !== payment.totalAmount
            ) {
                return prisma.payment.update({
                    where: { id: payment.id },
                    data: {
                        status: 'MISMATCH',
                        lastError: `total_amount gateway ${reportedTotal} != ${payment.totalAmount}`,
                    },
                });
            }

            const paidAt = remote.paid_at ? new Date(remote.paid_at) : new Date();
            const updated = await prisma.payment.update({
                where: { id: payment.id },
                data: { status: 'PAID', paidAt },
            });
            await markReferencePaid(updated, paidAt);
            return updated;
        }

        const remoteStatus = String(remote.status || '').toLowerCase();
        if (remoteStatus === 'expired' || remoteStatus === 'cancelled') {
            return prisma.payment.update({
                where: { id: payment.id },
                data: { status: remoteStatus.toUpperCase() },
            });
        }
    } catch (error) {
        // Gateway tidak bisa dihubungi: tetap kembalikan status lokal.
        console.warn('[payments] polling gagal:', error.message);
    }

    return payment;
}

/**
 * POST /api/payments/qrisgate/transaksi
 * Membuat sesi pembayaran QRISGate untuk transaksi pajak potong hewan.
 */
router.post('/qrisgate/transaksi', protect, async (req, res) => {
    try {
        const transaksiId = Number(req.body.transaksiId);
        if (!Number.isInteger(transaksiId) || transaksiId < 1) {
            return res.status(400).json({ status: false, message: 'transaksiId tidak valid.' });
        }

        const paymentMethod = req.body.paymentMethod
            ? String(req.body.paymentMethod).toUpperCase()
            : 'QRIS';
        if (!PAYMENT_METHODS.has(paymentMethod)) {
            return res.status(400).json({
                status: false,
                message: 'paymentMethod harus QRIS, BANK_TRANSFER, atau ANY.',
            });
        }
        const bankCode = req.body.bankCode ? String(req.body.bankCode).toUpperCase() : null;
        if (paymentMethod === 'BANK_TRANSFER' && !bankCode) {
            return res.status(400).json({ status: false, message: 'bankCode wajib untuk BANK_TRANSFER.' });
        }

        const transaksi = await prisma.transaksi.findUnique({ where: { id: transaksiId } });
        if (!transaksi) return res.status(404).json({ status: false, message: 'Transaksi tidak ditemukan.' });
        if (!canAccessTransaksi(req.user, transaksi)) {
            return res.status(403).json({ status: false, message: 'Tidak berhak membayar transaksi ini.' });
        }
        if (transaksi.status === 'LUNAS') {
            return res.status(409).json({ status: false, message: 'Transaksi sudah lunas.' });
        }
        if (transaksi.status === 'VOID') {
            return res.status(409).json({ status: false, message: 'Transaksi sudah dibatalkan.' });
        }
        if (transaksi.metode === 'TUNAI') {
            return res.status(400).json({ status: false, message: 'Transaksi tunai tidak memakai pembayaran gateway.' });
        }

        const nominal = Number(transaksi.nominal) || 0;
        const biayaAdmin = Math.max(0, Number(transaksi.biayaAdmin ?? 0));
        const totalTagihan = Number(transaksi.totalBayar ?? 0);
        const baseAmount = totalTagihan > 0 ? totalTagihan : nominal + biayaAdmin;
        if (!Number.isInteger(baseAmount) || baseAmount < 1) {
            return res.status(400).json({ status: false, message: 'Nominal transaksi tidak valid.' });
        }

        const pesta = await prisma.pesta.findUnique({
            where: { id: transaksi.pestaId },
            select: { namaPemilik: true },
        });

        const externalOrderId = `TRX-${transaksi.id}-${Date.now().toString(36)}-${crypto.randomBytes(3).toString('hex')}`;
        const payment = await createSession({
            referenceType: 'TRANSACTION',
            referenceId: transaksi.id,
            externalOrderId,
            baseAmount,
            customerName: (pesta && pesta.namaPemilik) || req.user.name || 'Wajib pajak',
            paymentMethod,
            bankCode,
        });

        await prisma.transaksi.update({
            where: { id: transaksi.id },
            data: { gatewayRef: payment.externalOrderId },
        });

        return res.status(201).json({
            status: true,
            message: 'Sesi pembayaran dibuat.',
            data: sessionResponse(payment, {
                transaksiId: transaksi.id,
                kodeStruk: transaksi.kodeStruk,
            }),
        });
    } catch (error) {
        return handleError(res, error, 'checkout-transaksi');
    }
});

/**
 * POST /api/payments/qrisgate/checkout
 * Jalur lama untuk model Order (dipertahankan agar klien lama tidak rusak).
 */
router.post('/qrisgate/checkout', protect, async (req, res) => {
    try {
        const orderId = Number(req.body.orderId);
        const paymentMethod = req.body.paymentMethod ? String(req.body.paymentMethod).toUpperCase() : null;
        const bankCode = req.body.bankCode ? String(req.body.bankCode).toUpperCase() : null;

        if (!Number.isInteger(orderId) || orderId < 1) {
            return res.status(400).json({ status: false, message: 'orderId tidak valid.' });
        }
        if (paymentMethod && !PAYMENT_METHODS.has(paymentMethod)) {
            return res.status(400).json({ status: false, message: 'paymentMethod harus QRIS, BANK_TRANSFER, atau ANY.' });
        }
        if (paymentMethod === 'BANK_TRANSFER' && !bankCode) {
            return res.status(400).json({ status: false, message: 'bankCode wajib untuk BANK_TRANSFER.' });
        }

        const order = await prisma.order.findUnique({ where: { id: orderId } });
        if (!order) return res.status(404).json({ status: false, message: 'Order tidak ditemukan.' });

        const isOwner = order.userId === req.user.id;
        if (!isOwner && !isAdmin(req.user)) {
            return res.status(403).json({ status: false, message: 'Tidak berhak membayar order ini.' });
        }
        if (order.paymentStatus === 'PAID') {
            return res.status(409).json({ status: false, message: 'Order sudah lunas.' });
        }

        const baseAmount = Number(order.totalAmount);
        if (!Number.isInteger(baseAmount) || baseAmount < 1) {
            return res.status(400).json({
                status: false,
                message: 'Total order harus berupa Rupiah bulat minimal 1.',
            });
        }

        const externalOrderId = `ORD-${order.id}-${Date.now().toString(36)}-${crypto.randomBytes(3).toString('hex')}`;
        const payment = await createSession({
            referenceType: 'ORDER',
            referenceId: order.id,
            externalOrderId,
            baseAmount,
            customerName: req.user.name || 'Pelanggan',
            paymentMethod,
            bankCode,
        });

        return res.status(201).json({
            status: true,
            message: 'Sesi pembayaran dibuat.',
            data: sessionResponse(payment, { orderId: order.id }),
        });
    } catch (error) {
        return handleError(res, error, 'checkout');
    }
});

/**
 * GET /api/payments/qrisgate/:externalOrderId
 * Status pembayaran lokal + fallback polling ke QRISGate.
 */
router.get('/qrisgate/:externalOrderId', protect, async (req, res) => {
    try {
        let payment = await prisma.payment.findUnique({
            where: { externalOrderId: req.params.externalOrderId },
        });
        if (!payment) return res.status(404).json({ status: false, message: 'Pembayaran tidak ditemukan.' });

        let extra = {};
        if (payment.referenceType === 'ORDER' && payment.referenceId) {
            const order = await prisma.order.findUnique({ where: { id: payment.referenceId } });
            if (!isAdmin(req.user) && !(order && order.userId === req.user.id)) {
                return res.status(403).json({ status: false, message: 'Tidak berhak melihat pembayaran ini.' });
            }
        } else if (payment.referenceType === 'TRANSACTION' && payment.referenceId) {
            const transaksi = await prisma.transaksi.findUnique({ where: { id: payment.referenceId } });
            if (!canAccessTransaksi(req.user, transaksi)) {
                return res.status(403).json({ status: false, message: 'Tidak berhak melihat pembayaran ini.' });
            }
            if (transaksi) {
                extra = { transaksiId: transaksi.id, kodeStruk: transaksi.kodeStruk, transaksiStatus: transaksi.status };
            }
        }

        payment = await syncPaymentFromGateway(payment);

        return res.status(200).json({
            status: true,
            data: sessionResponse(payment, extra),
        });
    } catch (error) {
        return handleError(res, error, 'status');
    }
});

module.exports = router;
