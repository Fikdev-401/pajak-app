const express = require('express');
const prisma = require('../db');
const { verifyWebhookSignature } = require('../lib/qrisgate');
const { markReferencePaid } = require('../lib/paymentSync');

const router = express.Router();

/**
 * POST /api/webhooks/qrisgate
 * Body harus byte mentah: router ini dipasang SEBELUM express.json() di app.js.
 */
router.post('/', express.raw({ type: '*/*', limit: '1mb' }), async (req, res) => {
    const rawBody = Buffer.isBuffer(req.body) ? req.body : null;
    if (!rawBody || rawBody.length === 0) {
        return res.status(400).json({ received: false, message: 'Body kosong.' });
    }

    const check = verifyWebhookSignature({
        rawBody,
        timestamp: req.headers['x-qrisgate-timestamp'],
        signature: req.headers['x-qrisgate-signature'],
    });
    if (!check.ok) {
        console.warn('[webhook] signature ditolak:', check.reason);
        return res.status(401).json({ received: false, message: 'Signature tidak valid.' });
    }

    let payload;
    try {
        payload = JSON.parse(rawBody.toString('utf8'));
    } catch {
        return res.status(400).json({ received: false, message: 'Payload bukan JSON valid.' });
    }

    const event = String(payload.event || '');
    const externalOrderId = payload.external_order_id;

    const deliveryId =
        req.headers['x-qrisgate-delivery-id'] ||
        `${event}:${payload.transaction_id || externalOrderId}:${payload.paid_at || ''}`;

    try {
        const seen = await prisma.webhookEvent.findUnique({ where: { deliveryId } });
        if (seen) return res.status(200).json({ received: true, duplicate: true });

        if (externalOrderId) {
            const payment = await prisma.payment.findUnique({
                where: { externalOrderId: String(externalOrderId) },
            });

            if (payment) {
                if (event === 'payment.paid') {
                    const reportedTotal = Number(payload.total_amount);
                    if (
                        payment.totalAmount !== null &&
                        Number.isFinite(reportedTotal) &&
                        reportedTotal !== payment.totalAmount
                    ) {
                        await prisma.payment.update({
                            where: { id: payment.id },
                            data: {
                                status: 'MISMATCH',
                                lastError: `total_amount webhook ${reportedTotal} != ${payment.totalAmount}`,
                            },
                        });
                    } else {
                        const paidAt = payload.paid_at ? new Date(payload.paid_at) : payment.paidAt || new Date();
                        let updated = payment;
                        if (payment.status !== 'PAID') {
                            updated = await prisma.payment.update({
                                where: { id: payment.id },
                                data: { status: 'PAID', paidAt },
                            });
                        }
                        try {
                            // Idempoten: pengiriman ulang webhook tetap memastikan transaksi lunas.
                            await markReferencePaid(updated, paidAt);
                        } catch (error) {
                            console.error('[webhook] gagal melunasi referensi:', error.message);
                        }
                    }
                } else if (event === 'payment.expired' && payment.status === 'PENDING') {
                    await prisma.payment.update({ where: { id: payment.id }, data: { status: 'EXPIRED' } });
                } else if (event === 'payment.cancelled' && payment.status === 'PENDING') {
                    await prisma.payment.update({ where: { id: payment.id }, data: { status: 'CANCELLED' } });
                }
            } else {
                console.warn('[webhook] payment tidak ditemukan:', externalOrderId);
            }
        }

        await prisma.webhookEvent.create({
            data: {
                deliveryId,
                event,
                payload,
            },
        }).catch((error) => {
            if (error.code !== 'P2002') throw error;
        });

        return res.status(200).json({ received: true });
    } catch (error) {
        console.error('[webhook] gagal memproses:', error);
        return res.status(500).json({ received: false });
    }
});

module.exports = router;
