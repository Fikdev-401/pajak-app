const prisma = require('../db');

/**
 * Menandai referensi pembayaran (Transaksi operasional atau Order lama) sebagai lunas.
 * Dipakai oleh webhook dan endpoint polling status agar keduanya konsisten.
 *
 * - Transaksi hanya dilunasi dari status PENDING; transaksi VOID tidak diubah
 *   (pembayaran yang tetap masuk harus diselesaikan manual/refund).
 * - `paidAt` memakai waktu dari gateway, bukan waktu server.
 */
async function markReferencePaid(payment, paidAt) {
    const at = paidAt instanceof Date && !Number.isNaN(paidAt.getTime()) ? paidAt : new Date();

    if (payment.referenceType === 'TRANSACTION' && payment.referenceId) {
        const result = await prisma.transaksi.updateMany({
            where: { id: payment.referenceId, status: 'PENDING' },
            data: { status: 'LUNAS', paidAt: at },
        });
        if (result.count === 0) {
            console.warn(
                `[paymentSync] transaksi ${payment.referenceId} tidak dilunasi otomatis (bukan PENDING).`,
            );
        }
        return;
    }

    if (payment.referenceType === 'ORDER' && payment.referenceId) {
        await prisma.order.updateMany({
            where: { id: payment.referenceId },
            data: { paymentStatus: 'PAID' },
        });
    }
}

module.exports = { markReferencePaid };
