const express = require('express');
const prisma = require('../db');

const router = express.Router();

/**
 * Verifikasi publik struk (dipindai dari QR).
 * Sengaja tanpa NIK, nomor HP, dan alamat sesuai keputusan privasi.
 */
router.get('/verifikasi/:kode', async (req, res) => {
    try {
        const transaksi = await prisma.transaksi.findUnique({
            where: { kodeStruk: req.params.kode },
            include: { pesta: true },
        });
        if (!transaksi) {
            return res.status(404).json({ status: false, message: 'Struk tidak ditemukan.' });
        }
        if (transaksi.status === 'VOID') {
            return res.status(410).json({ status: false, message: 'Struk ini sudah dibatalkan.' });
        }

        return res.json({
            status: true,
            data: {
                kodeStruk: transaksi.kodeStruk,
                status: transaksi.status,
                jenisHewan: transaksi.jenisHewan,
                nominal: transaksi.nominal,
                metode: transaksi.metode,
                dibayarPada: transaksi.paidAt,
                diterbitkanPada: transaksi.createdAt,
                namaPesta: transaksi.pesta.namaPesta,
                tanggalAcara: transaksi.pesta.tanggalAcara,
                namaPemilik: transaksi.pesta.namaPemilik,
                kecamatan: transaksi.pesta.kecamatan,
                lembang: transaksi.pesta.lembang,
                noSuratIzin: transaksi.pesta.noSuratIzin,
            },
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memverifikasi struk.', error: error.message });
    }
});

module.exports = router;
