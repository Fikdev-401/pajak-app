const crypto = require('crypto');
const express = require('express');
const prisma = require('../db');
const { protect } = require('../middleware/authMiddleware');
const { staffProtect, adminOnly, reportProtect, writeProtect } = require('../middleware/staffProtect');
const { hitungRekonsiliasi } = require('../lib/rekonsiliasi');
const {
    scopeFor,
    pestaWhereFromScope,
    transaksiWhereFromScope,
    canAccessPesta,
    petuaWhereFromScope,
} = require('../lib/akses');

const router = express.Router();

const JENIS_HEWAN = new Set(['KERBAU', 'BABI']);
const METODE = new Set(['TUNAI', 'TRANSFER', 'QRIS', 'DANA', 'BRIVA']);

// Akun yang boleh ditautkan sebagai pemilik pesta. USER adalah role baru;
// CUSTOMER/PEMILIK_PESTA adalah alias lama yang dirapikan saat ditautkan.
const PEMILIK_ROLES = new Set(['USER', 'CUSTOMER', 'PEMILIK_PESTA']);

function badRequest(res, message) {
    return res.status(400).json({ status: false, message });
}

function parseDate(value, fallback) {
    if (!value) return fallback;
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
}

function generateKodeStruk() {
    const now = new Date();
    const y = now.getFullYear();
    const m = String(now.getMonth() + 1).padStart(2, '0');
    const d = String(now.getDate()).padStart(2, '0');
    const suffix = crypto.randomBytes(2).toString('hex').toUpperCase();
    return `TRX-${y}${m}${d}-${suffix}`;
}

// ------------------------------------------------------------------
// Tarif pajak
// ------------------------------------------------------------------
router.get('/tarif', protect, async (req, res) => {
    try {
        const tarif = await prisma.tarifPajak.findMany({ orderBy: { jenisHewan: 'asc' } });
        return res.json({ status: true, data: tarif });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat tarif.', error: error.message });
    }
});

router.put('/tarif/:jenisHewan', protect, adminOnly, async (req, res) => {
    try {
        const jenisHewan = String(req.params.jenisHewan).toUpperCase();
        if (!JENIS_HEWAN.has(jenisHewan)) return badRequest(res, 'Jenis hewan harus KERBAU atau BABI.');

        const nominal = Number(req.body.nominal);
        if (!Number.isInteger(nominal) || nominal < 1) return badRequest(res, 'Nominal harus Rupiah bulat minimal 1.');

        const tarif = await prisma.tarifPajak.upsert({
            where: { jenisHewan },
            update: { nominal, updatedBy: req.user.id },
            create: { jenisHewan, nominal, updatedBy: req.user.id },
        });
        return res.json({ status: true, message: 'Tarif disimpan.', data: tarif });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal menyimpan tarif.', error: error.message });
    }
});

// ------------------------------------------------------------------
// Pesta
// ------------------------------------------------------------------
router.get('/pesta', protect, async (req, res) => {
    try {
        const q = (req.query.q || '').toString().trim();
        const scope = await scopeFor(req.user);
        const where = pestaWhereFromScope(scope);
        if (q) {
            where.OR = [
                { namaPesta: { contains: q } },
                { namaPemilik: { contains: q } },
                { noSuratIzin: { contains: q } },
            ];
        }
        const pesta = await prisma.pesta.findMany({
            where,
            orderBy: { tanggalAcara: 'desc' },
            take: 100,
            include: {
                _count: { select: { transaksi: true } },
                pemilik: { select: { id: true, email: true, name: true } },
            },
        });
        return res.json({ status: true, data: pesta });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat pesta.', error: error.message });
    }
});

router.get('/pesta/:id', protect, async (req, res) => {
    try {
        const id = Number(req.params.id);
        if (!Number.isInteger(id)) return badRequest(res, 'ID pesta tidak valid.');
        const pesta = await prisma.pesta.findUnique({
            where: { id },
            include: {
                transaksi: { orderBy: { createdAt: 'desc' } },
                pemilik: { select: { id: true, email: true, name: true } },
            },
        });
        if (!pesta) return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });
        const scope = await scopeFor(req.user);
        if (!canAccessPesta(scope, pesta)) {
            return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });
        }
        return res.json({ status: true, data: pesta });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat pesta.', error: error.message });
    }
});

router.post('/pesta', protect, staffProtect, async (req, res) => {
    try {
        const body = req.body || {};
        const clientRef = String(body.clientRef || '').trim() || null;

        // Idempotensi sync offline: clientRef yang sama mengembalikan data lama.
        if (clientRef) {
            const existing = await prisma.pesta.findUnique({ where: { clientRef } });
            if (existing) {
                return res.json({ status: true, message: 'Pesta sudah tersinkron.', data: existing });
            }
        }

        const required = ['namaPesta', 'tanggalAcara', 'namaPemilik', 'alamat', 'noHp', 'kecamatan', 'lembang', 'noSuratIzin'];
        const missing = required.filter((key) => !String(body[key] || '').trim());
        if (missing.length) return badRequest(res, `Field wajib belum diisi: ${missing.join(', ')}.`);

        const tanggalAcara = parseDate(body.tanggalAcara, null);
        if (!tanggalAcara) return badRequest(res, 'Tanggal acara tidak valid.');

        let pemilikUserId = null;
        const pemilikEmail = String(body.pemilikEmail || '').trim().toLowerCase();
        if (pemilikEmail) {
            const pemilik = await prisma.user.findUnique({ where: { email: pemilikEmail } });
            const peran = String(pemilik?.role || '').toUpperCase();
            if (!pemilik || !PEMILIK_ROLES.has(peran)) {
                return badRequest(res, 'Email pemilik harus akun warga dengan peran USER.');
            }
            pemilikUserId = pemilik.id;
            // Rapikan akun lama saat pertama kali ditautkan ke pesta.
            if (peran !== 'USER') {
                await prisma.user.update({
                    where: { id: pemilik.id },
                    data: { role: 'USER' },
                });
            }
        }

        const pesta = await prisma.pesta.create({
            data: {
                clientRef,
                namaPesta: String(body.namaPesta).trim(),
                tanggalAcara,
                namaPemilik: String(body.namaPemilik).trim(),
                nik: body.nik ? String(body.nik).trim() : null,
                alamat: String(body.alamat).trim(),
                noHp: String(body.noHp).trim(),
                kecamatan: String(body.kecamatan).trim(),
                lembang: String(body.lembang).trim(),
                noSuratIzin: String(body.noSuratIzin).trim(),
                ditujukanUntuk: body.ditujukanUntuk ? String(body.ditujukanUntuk).trim() : null,
                catatan: body.catatan ? String(body.catatan).trim() : null,
                pemilikUserId,
                createdBy: req.user.id,
            },
            include: {
                pemilik: { select: { id: true, email: true, name: true } },
            },
        });
        return res.status(201).json({ status: true, message: 'Pesta disimpan.', data: pesta });
    } catch (error) {
        if (error.code === 'P2002') {
            const clientRef = String(req.body?.clientRef || '').trim();
            if (clientRef) {
                const existing = await prisma.pesta.findUnique({ where: { clientRef } });
                if (existing) {
                    return res.json({ status: true, message: 'Pesta sudah tersinkron.', data: existing });
                }
            }
            return res.status(409).json({ status: false, message: 'Nomor surat izin sudah dipakai.' });
        }
        return res.status(500).json({ status: false, message: 'Gagal menyimpan pesta.', error: error.message });
    }
});

// Menautkan pesta lama ke akun warga, atau melepas tautannya (email kosong).
router.put('/pesta/:id/pemilik', protect, staffProtect, async (req, res) => {
    try {
        const id = Number(req.params.id);
        if (!Number.isInteger(id)) return badRequest(res, 'ID pesta tidak valid.');

        const pesta = await prisma.pesta.findUnique({ where: { id } });
        if (!pesta) return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });

        const pemilikEmail = String(req.body?.pemilikEmail || '').trim().toLowerCase();
        let pemilikUserId = null;
        if (pemilikEmail) {
            const pemilik = await prisma.user.findUnique({ where: { email: pemilikEmail } });
            const peran = String(pemilik?.role || '').toUpperCase();
            if (!pemilik || !PEMILIK_ROLES.has(peran)) {
                return badRequest(res, 'Email pemilik harus akun warga dengan peran USER.');
            }
            pemilikUserId = pemilik.id;
            if (peran !== 'USER') {
                await prisma.user.update({
                    where: { id: pemilik.id },
                    data: { role: 'USER' },
                });
            }
        }

        const updated = await prisma.pesta.update({
            where: { id },
            data: { pemilikUserId },
            include: {
                pemilik: { select: { id: true, email: true, name: true } },
                _count: { select: { transaksi: true } },
            },
        });
        return res.json({
            status: true,
            message: pemilikUserId ? 'Pemilik pesta ditautkan.' : 'Tautan pemilik dilepas.',
            data: updated,
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal menautkan pemilik pesta.', error: error.message });
    }
});

// ------------------------------------------------------------------
// Transaksi
// ------------------------------------------------------------------
router.get('/transaksi', protect, async (req, res) => {
    try {
        const status = (req.query.status || '').toString().toUpperCase();
        const dari = req.query.dari ? parseDate(req.query.dari, null) : null;
        const sampai = req.query.sampai ? parseDate(req.query.sampai, null) : null;
        if (req.query.dari && !dari) return badRequest(res, 'Tanggal awal tidak valid.');
        if (req.query.sampai && !sampai) return badRequest(res, 'Tanggal akhir tidak valid.');
        if (dari && sampai && dari > sampai) {
            return badRequest(res, 'Tanggal awal harus sebelum tanggal akhir.');
        }

        const scope = await scopeFor(req.user);
        const where = { ...transaksiWhereFromScope(scope) };
        if (status) where.status = status;
        if (dari || sampai) {
            where.createdAt = {
                ...(dari ? { gte: dari } : {}),
                ...(sampai ? { lte: sampai } : {}),
            };
        }
        const transaksi = await prisma.transaksi.findMany({
            where,
            orderBy: { createdAt: 'desc' },
            take: 100,
        });
        const pestaIds = [...new Set(transaksi.map((item) => item.pestaId))];
        const pesta = await prisma.pesta.findMany({ where: { id: { in: pestaIds } } });
        const petaPesta = new Map(pesta.map((item) => [item.id, item]));

        // Status pembayaran QRISGate terakhir (sesi terbaru) untuk badge di daftar/dashboard.
        const pembayaran = transaksi.length
            ? await prisma.payment.findMany({
                  where: {
                      referenceType: 'TRANSACTION',
                      referenceId: { in: transaksi.map((item) => item.id) },
                  },
                  orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
                  select: {
                      id: true,
                      externalOrderId: true,
                      referenceId: true,
                      status: true,
                      paymentMethod: true,
                      baseAmount: true,
                      uniqueCode: true,
                      totalAmount: true,
                      expiresAt: true,
                      paidAt: true,
                  },
              })
            : [];
        const petaPembayaran = new Map();
        for (const item of pembayaran) {
            if (!petaPembayaran.has(item.referenceId)) petaPembayaran.set(item.referenceId, item);
        }

        const data = transaksi.map((item) => ({
            ...item,
            pesta: petaPesta.get(item.pestaId) || null,
            pembayaran: petaPembayaran.get(item.id) || null,
        }));
        return res.json({ status: true, data });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat transaksi.', error: error.message });
    }
});

router.get('/transaksi/:kode', protect, async (req, res) => {
    try {
        const transaksi = await prisma.transaksi.findUnique({
            where: { kodeStruk: req.params.kode },
            include: { pesta: true },
        });
        if (!transaksi) return res.status(404).json({ status: false, message: 'Transaksi tidak ditemukan.' });
        const scope = await scopeFor(req.user);
        if (!canAccessPesta(scope, transaksi.pesta)) {
            return res.status(404).json({ status: false, message: 'Transaksi tidak ditemukan.' });
        }
        return res.json({ status: true, data: transaksi });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat transaksi.', error: error.message });
    }
});

router.post('/transaksi', protect, staffProtect, async (req, res) => {
    try {
        const body = req.body || {};
        const clientRef = String(body.clientRef || '').trim() || null;

        // Idempotensi sync offline: jangan buat transaksi ganda saat retry.
        if (clientRef) {
            const existing = await prisma.transaksi.findUnique({
                where: { clientRef },
                include: { pesta: true },
            });
            if (existing) {
                return res.json({ status: true, message: 'Transaksi sudah tersinkron.', data: existing });
            }
        }

        let pestaId = Number(body.pestaId);
        const pestaClientRef = String(body.pestaClientRef || '').trim();
        if ((!Number.isInteger(pestaId) || pestaId <= 0) && pestaClientRef) {
            const pestaLokal = await prisma.pesta.findUnique({ where: { clientRef: pestaClientRef } });
            if (pestaLokal) pestaId = pestaLokal.id;
        }

        const jenisHewan = String(body.jenisHewan || '').toUpperCase();
        const metode = String(body.metode || '').toUpperCase();

        if (!Number.isInteger(pestaId)) return badRequest(res, 'Pilih pesta terlebih dahulu.');
        if (!JENIS_HEWAN.has(jenisHewan)) return badRequest(res, 'Jenis hewan harus KERBAU atau BABI.');
        if (!METODE.has(metode)) return badRequest(res, 'Metode pembayaran tidak valid.');

        const pesta = await prisma.pesta.findUnique({ where: { id: pestaId } });
        if (!pesta) return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });

        const tarif = await prisma.tarifPajak.findUnique({ where: { jenisHewan } });
        if (!tarif) {
            return res.status(409).json({
                status: false,
                message: `Tarif pajak untuk ${jenisHewan} belum diatur. Atur tarif terlebih dahulu.`,
            });
        }

        const lunas = metode === 'TUNAI';

        const transaksi = await prisma.transaksi.create({
            data: {
                clientRef,
                kodeStruk: generateKodeStruk(),
                pestaId,
                petugasId: req.user.id,
                jenisHewan,
                nominal: tarif.nominal,
                metode,
                status: lunas ? 'LUNAS' : 'PENDING',
                paidAt: lunas ? new Date() : null,
            },
            include: { pesta: true },
        });
        return res.status(201).json({ status: true, message: 'Transaksi dibuat.', data: transaksi });
    } catch (error) {
        if (error.code === 'P2002') {
            const clientRef = String(req.body?.clientRef || '').trim();
            if (clientRef) {
                const existing = await prisma.transaksi.findUnique({
                    where: { clientRef },
                    include: { pesta: true },
                });
                if (existing) {
                    return res.json({ status: true, message: 'Transaksi sudah tersinkron.', data: existing });
                }
            }
            return res.status(409).json({ status: false, message: 'Kode struk bentrok, coba lagi.' });
        }
        return res.status(500).json({ status: false, message: 'Gagal membuat transaksi.', error: error.message });
    }
});

router.post('/transaksi/:id/void', protect, adminOnly, async (req, res) => {
    try {
        const id = Number(req.params.id);
        const reason = String(req.body.reason || '').trim();
        if (!Number.isInteger(id)) return badRequest(res, 'ID transaksi tidak valid.');
        if (reason.length < 5) return badRequest(res, 'Alasan pembatalan wajib diisi minimal 5 karakter.');

        const transaksi = await prisma.transaksi.findUnique({ where: { id } });
        if (!transaksi) return res.status(404).json({ status: false, message: 'Transaksi tidak ditemukan.' });
        if (transaksi.status === 'VOID') return badRequest(res, 'Transaksi sudah dibatalkan.');

        const updated = await prisma.transaksi.update({
            where: { id },
            data: { status: 'VOID', voidReason: reason, voidBy: req.user.id, voidAt: new Date() },
        });
        return res.json({ status: true, message: 'Transaksi dibatalkan.', data: updated });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal membatalkan transaksi.', error: error.message });
    }
});

// ------------------------------------------------------------------
// Petua'
// ------------------------------------------------------------------
router.get('/petua', protect, async (req, res) => {
    try {
        const scope = await scopeFor(req.user);
        const where = await petuaWhereFromScope(scope);
        const petua = await prisma.petua.findMany({ where, orderBy: { createdAt: 'desc' }, take: 100 });
        return res.json({ status: true, data: petua });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat petua.', error: error.message });
    }
});

router.post('/petua', protect, writeProtect, async (req, res) => {
    try {
        const body = req.body || {};
        const clientRef = String(body.clientRef || '').trim() || null;

        if (clientRef) {
            const existing = await prisma.petua.findUnique({ where: { clientRef } });
            if (existing) {
                return res.json({ status: true, message: 'Petua sudah tersinkron.', data: existing });
            }
        }

        const jenis = String(body.jenis || '').toUpperCase();
        if (!['UANG', 'HEWAN'].includes(jenis)) return badRequest(res, 'Jenis petua harus UANG atau HEWAN.');

        const required = ['namaPesta', 'tanggalAcara', 'namaPemberi', 'ditujukanKepada'];
        const missing = required.filter((key) => !String(body[key] || '').trim());
        if (missing.length) return badRequest(res, `Field wajib belum diisi: ${missing.join(', ')}.`);

        const tanggalAcara = parseDate(body.tanggalAcara, null);
        if (!tanggalAcara) return badRequest(res, 'Tanggal acara tidak valid.');

        let nominal = null;
        let jenisHewan = null;
        let jumlahHewan = null;

        if (jenis === 'UANG') {
            nominal = Number(body.nominal);
            if (!Number.isInteger(nominal) || nominal < 1) return badRequest(res, 'Nominal uang harus Rupiah bulat minimal 1.');
        } else {
            jenisHewan = String(body.jenisHewan || '').toUpperCase();
            if (!JENIS_HEWAN.has(jenisHewan)) return badRequest(res, 'Jenis hewan harus KERBAU atau BABI.');
            jumlahHewan = Number(body.jumlahHewan);
            if (!Number.isInteger(jumlahHewan) || jumlahHewan < 1) return badRequest(res, 'Jumlah hewan minimal 1.');
        }

        const petua = await prisma.petua.create({
            data: {
                clientRef,
                namaPesta: String(body.namaPesta).trim(),
                tanggalAcara,
                jenis,
                nominal,
                jenisHewan,
                jumlahHewan,
                namaPemberi: String(body.namaPemberi).trim(),
                ditujukanKepada: String(body.ditujukanKepada).trim(),
                catatan: body.catatan ? String(body.catatan).trim() : null,
                createdBy: req.user.id,
            },
        });
        return res.status(201).json({ status: true, message: 'Petua\' disimpan.', data: petua });
    } catch (error) {
        if (error.code === 'P2002') {
            const clientRef = String(req.body?.clientRef || '').trim();
            if (clientRef) {
                const existing = await prisma.petua.findUnique({ where: { clientRef } });
                if (existing) {
                    return res.json({ status: true, message: 'Petua sudah tersinkron.', data: existing });
                }
            }
        }
        return res.status(500).json({ status: false, message: 'Gagal menyimpan petua.', error: error.message });
    }
});

// ------------------------------------------------------------------
// Laporan
// ------------------------------------------------------------------
router.get('/laporan/ringkasan', protect, reportProtect, async (req, res) => {
    try {
        const now = new Date();
        const defaultFrom = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const dari = parseDate(req.query.dari, defaultFrom);
        const sampai = parseDate(req.query.sampai, now);
        if (!dari || !sampai) return badRequest(res, 'Rentang tanggal tidak valid.');
        if (dari > sampai) return badRequest(res, 'Tanggal awal harus sebelum tanggal akhir.');

        const scope = await scopeFor(req.user);
        const semua = await prisma.transaksi.findMany({
            where: {
                createdAt: { gte: dari, lte: sampai },
                ...transaksiWhereFromScope(scope),
            },
            orderBy: { createdAt: 'desc' },
        });

        const lunas = semua.filter((item) => item.status === 'LUNAS');
        const pending = semua.filter((item) => item.status === 'PENDING');
        const voided = semua.filter((item) => item.status === 'VOID');

        const perJenis = {};
        const perMetode = {};
        let total = 0;
        for (const item of lunas) {
            total += item.nominal;
            perJenis[item.jenisHewan] = (perJenis[item.jenisHewan] || 0) + item.nominal;
            perMetode[item.metode] = (perMetode[item.metode] || 0) + item.nominal;
        }

        // Kode unik QRISGate bukan pajak dan bukan kelebihan bayar: hitung terpisah.
        const pembayaranLunas = lunas.length
            ? await prisma.payment.findMany({
                  where: {
                      referenceType: 'TRANSACTION',
                      referenceId: { in: lunas.map((item) => item.id) },
                      status: 'PAID',
                  },
                  orderBy: [{ paidAt: 'desc' }, { id: 'desc' }],
              })
            : [];
        const rekonsiliasi = hitungRekonsiliasi(lunas, pembayaranLunas);

        return res.json({
            status: true,
            data: {
                dari: dari.toISOString(),
                sampai: sampai.toISOString(),
                totalNominal: total,
                jumlahLunas: lunas.length,
                jumlahPending: pending.length,
                jumlahVoid: voided.length,
                perJenis,
                perMetode,
                rekonsiliasi,
            },
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat laporan.', error: error.message });
    }
});

module.exports = router;
