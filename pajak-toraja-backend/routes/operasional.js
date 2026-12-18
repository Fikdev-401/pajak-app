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
const {
    KATEGORI_PESTA,
    TANPA_KATEGORI,
    kategoriDari,
    offsetMenit,
    lokalKeUtc,
    parseTanggalLokal,
    bagianLokal,
    labelPeriode,
    rentangPeriode,
    filterTanggalBayar,
    namaPetugas,
    ringkasAcara,
    bangunRekap,
    bangunRekapAcara,
    bangunRekapKecamatan,
    bangunRekapPenyetor,
    bangunRekapKelurahan,
    bangunRekapPesta,
} = require('../lib/laporan');

const router = express.Router();

const JENIS_HEWAN = new Set(['KERBAU', 'BABI']);
const METODE = new Set(['TUNAI', 'TRANSFER', 'QRIS', 'DANA', 'BRIVA']);
const TRANSAKSI_INCLUDE = {
    pesta: true,
    petugas: { select: { id: true, name: true, email: true } },
};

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

function optionalText(value) {
    if (value === null || value === undefined) return null;
    const trimmed = String(value).trim();
    return trimmed || null;
}

function parseBiayaAdmin(raw) {
    if (raw === undefined || raw === null) return 0;
    if (typeof raw === 'string' && raw.trim() === '') return 0;
    if (typeof raw === 'boolean' || typeof raw === 'object') return null;
    const nilai = Number(raw);
    if (!Number.isInteger(nilai) || nilai < 0) return null;
    return nilai;
}

function parseRentangTanggal(value, offset, akhirHari) {
    const text = String(value || '').trim();
    if (!text) return null;
    if (/^\d{4}-\d{2}-\d{2}$/.test(text)) {
        return parseTanggalLokal(text, offset, akhirHari);
    }
    if (/^\d{4}-\d{2}-\d{2}T/.test(text)) {
        return parseDate(text, null);
    }
    return null;
}

function resolveRentangLaporan(query) {
    const offset = offsetMenit(query.tz);
    const kini = bagianLokal(new Date(), offset);
    const defaultDari = lokalKeUtc(kini.tahun, kini.bulan, 1, offset, false);
    const defaultSampai = lokalKeUtc(kini.tahun, kini.bulan, kini.tanggal, offset, true);

    const dari = query.dari ? parseRentangTanggal(query.dari, offset, false) : defaultDari;
    const sampai = query.sampai ? parseRentangTanggal(query.sampai, offset, true) : defaultSampai;
    return { offset, dari, sampai };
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
        const filterKategori = String(req.query.kategori || '').trim().toUpperCase();
        if (filterKategori) {
            where.kategori = filterKategori === TANPA_KATEGORI ? null : kategoriDari(filterKategori);
            if (filterKategori !== TANPA_KATEGORI && !where.kategori) {
                return badRequest(res, 'Kategori pesta tidak valid.');
            }
        }
        if (q) {
            where.OR = [
                { namaPesta: { contains: q } },
                { namaPemilik: { contains: q } },
                { noSuratIzin: { contains: q } },
                { alamatPesta: { contains: q } },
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

        const rawTanggalSelesai = body.tanggalSelesai ?? body.tanggalEnd;
        let tanggalSelesai = null;
        if (
            rawTanggalSelesai !== undefined &&
            rawTanggalSelesai !== null &&
            String(rawTanggalSelesai).trim() !== ''
        ) {
            tanggalSelesai =
                typeof rawTanggalSelesai === 'boolean'
                    ? null
                    : parseDate(rawTanggalSelesai, null);
            if (!tanggalSelesai) {
                return badRequest(res, 'Tanggal selesai acara tidak valid.');
            }
            // Izinkan tanggal selesai di hari yang sama ketika tanggalAcara masih memuat jam.
            if (tanggalSelesai.getTime() + 86400000 - 1 < tanggalAcara.getTime()) {
                return badRequest(res, 'Tanggal selesai tidak boleh sebelum tanggal mulai acara.');
            }
        }

        // Kategori wajib di aplikasi baru, tetapi tetap opsional di API agar
        // antrean offline dari versi lama tidak gagal sinkron.
        let kategori = null;
        if (String(body.kategori || '').trim()) {
            kategori = kategoriDari(body.kategori);
            if (!kategori) return badRequest(res, 'Kategori pesta harus RAMBU_SOLO atau RAMBU_TUKA.');
        }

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
                tanggalSelesai,
                namaPemilik: String(body.namaPemilik).trim(),
                nik: body.nik ? String(body.nik).trim() : null,
                alamat: String(body.alamat).trim(),
                alamatPesta: optionalText(body.alamatPesta),
                noHp: String(body.noHp).trim(),
                kecamatan: String(body.kecamatan).trim(),
                lembang: String(body.lembang).trim(),
                noSuratIzin: String(body.noSuratIzin).trim(),
                ditujukanUntuk: body.ditujukanUntuk ? String(body.ditujukanUntuk).trim() : null,
                catatan: body.catatan ? String(body.catatan).trim() : null,
                kategori,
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
        if (error.code === 'P2022') {
            return res.status(500).json({
                status: false,
                message: 'Struktur database belum diperbarui. Jalankan npx prisma migrate deploy && npx prisma generate di backend.',
                error: error.message,
            });
        }
        return res.status(500).json({ status: false, message: 'Gagal menyimpan pesta.', error: error.message });
    }
});

// Menautkan pesta lama ke akun warga, atau melepas tautannya (email kosong).
router.put('/pesta/:id/pemilik', protect, staffProtect, async (req, res) => {
    try {
        const id = Number(req.params.id);
        if (!Number.isInteger(id)) return badRequest(res, 'ID pesta tidak valid.');

        const pesta = await prisma.pesta.findUnique({
            where: { id },
            include: {
                pemilik: { select: { id: true, email: true, name: true } },
                _count: { select: { transaksi: true } },
            },
        });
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

// Mengubah kategori pesta dan mencatat siapa yang mengubahnya.
router.put('/pesta/:id/kategori', protect, staffProtect, async (req, res) => {
    try {
        const id = Number(req.params.id);
        if (!Number.isInteger(id)) return badRequest(res, 'ID pesta tidak valid.');

        const kategori = kategoriDari(req.body?.kategori);
        if (!kategori) return badRequest(res, 'Kategori pesta harus RAMBU_SOLO atau RAMBU_TUKA.');

        const pesta = await prisma.pesta.findUnique({
            where: { id },
            include: {
                pemilik: { select: { id: true, email: true, name: true } },
                _count: { select: { transaksi: true } },
            },
        });
        if (!pesta) return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });

        if (kategoriDari(pesta.kategori) === kategori) {
            return res.json({ status: true, message: 'Kategori pesta tidak berubah.', data: pesta });
        }

        const updated = await prisma.$transaction(async (tx) => {
            const hasil = await tx.pesta.update({
                where: { id },
                data: { kategori },
                include: {
                    pemilik: { select: { id: true, email: true, name: true } },
                    _count: { select: { transaksi: true } },
                },
            });
            await tx.pestaKategoriLog.create({
                data: {
                    pestaId: id,
                    dari: kategoriDari(pesta.kategori),
                    ke: kategori,
                    oleh: req.user.id,
                },
            });
            return hasil;
        });

        return res.json({
            status: true,
            message: `Kategori pesta diubah ke ${KATEGORI_PESTA[kategori]}.`,
            data: updated,
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal mengubah kategori pesta.', error: error.message });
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
            include: TRANSAKSI_INCLUDE,
        });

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
            include: TRANSAKSI_INCLUDE,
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
                include: TRANSAKSI_INCLUDE,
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

        const biayaAdmin = parseBiayaAdmin(body.biayaAdmin);
        if (biayaAdmin === null) {
            return badRequest(res, 'Biaya admin harus bilangan bulat minimal 0.');
        }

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
        const totalBayar = tarif.nominal + biayaAdmin;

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
                wajibPajakNama: optionalText(body.wajibPajakNama),
                wajibPajakAlamat: optionalText(body.wajibPajakAlamat),
                wajibPajakHp: optionalText(body.wajibPajakHp),
                yangDituju: optionalText(body.yangDituju),
                untukKeperluan: optionalText(body.untukKeperluan),
                keterangan: optionalText(body.keterangan),
                biayaAdmin,
                totalBayar,
            },
            include: TRANSAKSI_INCLUDE,
        });
        return res.status(201).json({ status: true, message: 'Transaksi dibuat.', data: transaksi });
    } catch (error) {
        if (error.code === 'P2002') {
            const clientRef = String(req.body?.clientRef || '').trim();
            if (clientRef) {
                const existing = await prisma.transaksi.findUnique({
                    where: { clientRef },
                    include: TRANSAKSI_INCLUDE,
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

// ------------------------------------------------------------------
// Laporan admin: detail acara, rekap periode, drill-down acara
// ------------------------------------------------------------------

/** Detail pemasukan satu pesta, lengkap dengan petugas penerima. */
router.get('/laporan/acara/:pestaId', protect, reportProtect, async (req, res) => {
    try {
        const pestaId = Number(req.params.pestaId);
        if (!Number.isInteger(pestaId)) return badRequest(res, 'ID pesta tidak valid.');

        const scope = await scopeFor(req.user);
        const pesta = await prisma.pesta.findUnique({
            where: { id: pestaId },
            include: {
                pemilik: { select: { id: true, email: true, name: true } },
                kategoriLog: {
                    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
                    include: { user: { select: { id: true, name: true, email: true } } },
                },
            },
        });
        if (!pesta || !canAccessPesta(scope, pesta)) {
            return res.status(404).json({ status: false, message: 'Pesta tidak ditemukan.' });
        }

        const transaksi = await prisma.transaksi.findMany({
            where: { pestaId },
            orderBy: [{ paidAt: 'desc' }, { createdAt: 'desc' }],
            include: { petugas: { select: { id: true, name: true, email: true } } },
        });

        const ringkasan = ringkasAcara(transaksi);
        const kategori = kategoriDari(pesta.kategori) || TANPA_KATEGORI;

        return res.json({
            status: true,
            data: {
                pesta: {
                    id: pesta.id,
                    namaPesta: pesta.namaPesta,
                    tanggalAcara: pesta.tanggalAcara,
                    kategori,
                    kategoriLabel: KATEGORI_PESTA[kategori] || 'Belum ditentukan',
                    namaPemilik: pesta.namaPemilik,
                    alamat: pesta.alamat,
                    noHp: pesta.noHp,
                    kecamatan: pesta.kecamatan,
                    lembang: pesta.lembang,
                    noSuratIzin: pesta.noSuratIzin,
                    pemilik: pesta.pemilik,
                },
                ringkasan,
                transaksi: transaksi.map((item) => ({
                    id: item.id,
                    kodeStruk: item.kodeStruk,
                    jenisHewan: item.jenisHewan,
                    nominal: item.nominal,
                    metode: item.metode,
                    status: item.status,
                    paidAt: item.paidAt,
                    createdAt: item.createdAt,
                    voidReason: item.voidReason,
                    voidAt: item.voidAt,
                    ...namaPetugas(item),
                })),
                riwayatKategori: pesta.kategoriLog.map((log) => ({
                    id: log.id,
                    dari: kategoriDari(log.dari) || TANPA_KATEGORI,
                    ke: kategoriDari(log.ke) || TANPA_KATEGORI,
                    pada: log.createdAt,
                    oleh: log.user
                        ? { id: log.user.id, nama: log.user.name || log.user.email, email: log.user.email }
                        : null,
                })),
            },
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat detail acara.', error: error.message });
    }
});

/** Rekap LUNAS per bulan/tahun, dipecah per kategori pesta. */
router.get('/laporan/rekap', protect, reportProtect, async (req, res) => {
    try {
        const mode = String(req.query.mode || 'bulan').toLowerCase() === 'tahun' ? 'tahun' : 'bulan';
        const offset = offsetMenit(req.query.tz);
        const kini = bagianLokal(new Date(), offset);

        const defaultDari =
            mode === 'tahun'
                ? lokalKeUtc(kini.tahun, 0, 1, offset, false)
                : lokalKeUtc(kini.tahun, kini.bulan, 1, offset, false);
        const defaultSampai = lokalKeUtc(kini.tahun, kini.bulan, kini.tanggal, offset, true);

        const dari = req.query.dari ? parseTanggalLokal(req.query.dari, offset, false) : defaultDari;
        const sampai = req.query.sampai ? parseTanggalLokal(req.query.sampai, offset, true) : defaultSampai;
        if (!dari || !sampai) return badRequest(res, 'Rentang tanggal tidak valid.');
        if (dari > sampai) return badRequest(res, 'Tanggal awal harus sebelum tanggal akhir.');

        const scope = await scopeFor(req.user);
        const transaksi = await prisma.transaksi.findMany({
            where: {
                status: 'LUNAS',
                AND: [transaksiWhereFromScope(scope), filterTanggalBayar(dari, sampai)],
            },
            select: {
                nominal: true,
                paidAt: true,
                createdAt: true,
                pesta: { select: { kategori: true } },
            },
        });

        const { total, periode } = bangunRekap({ transaksi, dari, sampai, mode, offset });

        return res.json({
            status: true,
            data: {
                mode,
                dari: dari.toISOString(),
                sampai: sampai.toISOString(),
                tzOffsetMinutes: offset,
                kategori: [
                    ...Object.entries(KATEGORI_PESTA).map(([kode, label]) => ({ kode, label })),
                    { kode: TANPA_KATEGORI, label: 'Belum ditentukan' },
                ],
                total,
                periode,
            },
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rekap.', error: error.message });
    }
});

/** Drill-down acara pada satu periode, opsional per kategori. */
router.get('/laporan/rekap/acara', protect, reportProtect, async (req, res) => {
    try {
        const mode = String(req.query.mode || 'bulan').toLowerCase() === 'tahun' ? 'tahun' : 'bulan';
        const offset = offsetMenit(req.query.tz);
        const periode = String(req.query.periode || '').trim();
        const rentang = rentangPeriode(periode, mode, offset);
        if (!rentang) return badRequest(res, 'Periode tidak valid. Gunakan format 2026-12 atau 2026.');

        const kategoriQuery = String(req.query.kategori || '').trim().toUpperCase();
        let kategoriFilter;
        if (kategoriQuery) {
            kategoriFilter = kategoriQuery === TANPA_KATEGORI ? null : kategoriDari(kategoriQuery);
            if (kategoriQuery !== TANPA_KATEGORI && !kategoriFilter) {
                return badRequest(res, 'Kategori tidak valid.');
            }
        }

        const scope = await scopeFor(req.user);
        const and = [transaksiWhereFromScope(scope), filterTanggalBayar(rentang.dari, rentang.sampai)];
        if (kategoriQuery) {
            and.push({ pesta: { is: { kategori: kategoriFilter } } });
        }

        const transaksi = await prisma.transaksi.findMany({
            where: { status: 'LUNAS', AND: and },
            select: {
                nominal: true,
                paidAt: true,
                createdAt: true,
                pesta: {
                    select: {
                        id: true,
                        namaPesta: true,
                        tanggalAcara: true,
                        kategori: true,
                        kecamatan: true,
                        namaPemilik: true,
                    },
                },
            },
        });

        const { total, acara } = bangunRekapAcara(transaksi);

        return res.json({
            status: true,
            data: {
                mode,
                periode,
                label: labelPeriode(periode, mode),
                kategori: kategoriQuery || null,
                dari: rentang.dari.toISOString(),
                sampai: rentang.sampai.toISOString(),
                tzOffsetMinutes: offset,
                total,
                acara,
            },
        });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rincian acara.', error: error.message });
    }
});

/** Rekap penerimaan per kecamatan dan per pesta (LUNAS). */
router.get('/laporan/rekap/kecamatan', protect, reportProtect, async (req, res) => {
    try {
        const { offset, dari, sampai } = resolveRentangLaporan(req.query);
        if (!dari || !sampai) return badRequest(res, 'Rentang tanggal tidak valid.');
        if (dari > sampai) return badRequest(res, 'Tanggal awal harus sebelum tanggal akhir.');

        const scope = await scopeFor(req.user);
        const [pestaList, transaksiList] = await Promise.all([
            prisma.pesta.findMany({
                where: pestaWhereFromScope(scope),
                select: {
                    id: true,
                    namaPesta: true,
                    tanggalAcara: true,
                    kategori: true,
                    kecamatan: true,
                    catatan: true,
                    namaPemilik: true,
                },
                orderBy: [{ tanggalAcara: 'asc' }, { id: 'asc' }],
            }),
            prisma.transaksi.findMany({
                where: {
                    status: 'LUNAS',
                    AND: [transaksiWhereFromScope(scope), filterTanggalBayar(dari, sampai)],
                },
                select: {
                    id: true,
                    pestaId: true,
                    jenisHewan: true,
                    nominal: true,
                    status: true,
                    paidAt: true,
                    createdAt: true,
                    pesta: {
                        select: {
                            id: true,
                            namaPesta: true,
                            tanggalAcara: true,
                            kategori: true,
                            kecamatan: true,
                            catatan: true,
                            namaPemilik: true,
                        },
                    },
                },
            }),
        ]);

        const data = bangunRekapKecamatan({
            pestaList,
            transaksiList,
            kecamatan: req.query.kecamatan,
            dari,
            sampai,
            tzOffsetMinutes: offset,
        });

        return res.json({ status: true, data });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rekap kecamatan.', error: error.message });
    }
});

/** Rekap daftar penyetor (transaksi LUNAS) lengkap dengan tarif dan biaya admin. */
router.get('/laporan/rekap/penyetor', protect, reportProtect, async (req, res) => {
    try {
        const { offset, dari, sampai } = resolveRentangLaporan(req.query);
        if (!dari || !sampai) return badRequest(res, 'Rentang tanggal tidak valid.');
        if (dari > sampai) return badRequest(res, 'Tanggal awal harus sebelum tanggal akhir.');

        const scope = await scopeFor(req.user);
        const [tarifList, transaksiList] = await Promise.all([
            prisma.tarifPajak.findMany(),
            prisma.transaksi.findMany({
                where: {
                    status: 'LUNAS',
                    AND: [transaksiWhereFromScope(scope), filterTanggalBayar(dari, sampai)],
                },
                include: { pesta: true },
                orderBy: [{ paidAt: 'asc' }, { createdAt: 'asc' }, { id: 'asc' }],
            }),
        ]);

        const tarifMap = {};
        for (const item of tarifList) {
            tarifMap[String(item.jenisHewan || '').toUpperCase()] = item.nominal;
        }

        const data = bangunRekapPenyetor({
            transaksiList,
            tarifMap,
            kecamatan: req.query.kecamatan,
            dari,
            sampai,
            tzOffsetMinutes: offset,
        });

        return res.json({ status: true, data });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rekap penyetor.', error: error.message });
    }
});

/** Rekap penerimaan per kelurahan/lembang (transaksi LUNAS) pada bulan/tahun tertentu. */
router.get('/laporan/rekap/kelurahan', protect, reportProtect, async (req, res) => {
    try {
        const offset = offsetMenit(req.query.tz);
        const kini = bagianLokal(new Date(), offset);

        const rawBulan = req.query.bulan !== undefined && String(req.query.bulan).trim() !== ''
            ? Number(req.query.bulan)
            : kini.bulan + 1;
        const rawTahun = req.query.tahun !== undefined && String(req.query.tahun).trim() !== ''
            ? Number(req.query.tahun)
            : kini.tahun;

        if (!Number.isInteger(rawBulan) || rawBulan < 1 || rawBulan > 12) {
            return badRequest(res, 'Bulan harus bilangan bulat 1 sampai 12.');
        }
        if (!Number.isInteger(rawTahun) || rawTahun < 1900 || rawTahun > 2200) {
            return badRequest(res, 'Tahun tidak valid.');
        }

        const rentang = rentangPeriode(`${rawTahun}-${String(rawBulan).padStart(2, '0')}`, 'bulan', offset);
        if (!rentang) return badRequest(res, 'Periode bulan/tahun tidak valid.');

        const scope = await scopeFor(req.user);
        const transaksiList = await prisma.transaksi.findMany({
            where: {
                status: 'LUNAS',
                AND: [transaksiWhereFromScope(scope), filterTanggalBayar(rentang.dari, rentang.sampai)],
            },
            include: { pesta: true },
            orderBy: [{ paidAt: 'asc' }, { createdAt: 'asc' }, { id: 'asc' }],
        });

        const data = bangunRekapKelurahan({
            transaksiList,
            bulan: rawBulan,
            tahun: rawTahun,
            kecamatan: req.query.kecamatan,
            kelurahan: req.query.kelurahan,
            dari: rentang.dari,
            sampai: rentang.sampai,
            tzOffsetMinutes: offset,
        });

        return res.json({ status: true, data });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rekap kelurahan.', error: error.message });
    }
});

/** Rekap transaksi LUNAS per pesta. */
router.get('/laporan/rekap/pesta', protect, reportProtect, async (req, res) => {
    try {
        const offset = offsetMenit(req.query.tz);
        const kini = bagianLokal(new Date(), offset);

        const hasBulan = req.query.bulan !== undefined && String(req.query.bulan).trim() !== '';
        const hasTahun = req.query.tahun !== undefined && String(req.query.tahun).trim() !== '';

        let rentang = null;
        if (hasBulan || hasTahun) {
            const tahun = hasTahun ? Number(req.query.tahun) : kini.tahun;
            if (!Number.isInteger(tahun) || tahun < 1900 || tahun > 2200) {
                return badRequest(res, 'Tahun tidak valid.');
            }
            if (hasBulan) {
                const bulan = Number(req.query.bulan);
                if (!Number.isInteger(bulan) || bulan < 1 || bulan > 12) {
                    return badRequest(res, 'Bulan harus bilangan bulat 1 sampai 12.');
                }
                rentang = rentangPeriode(`${tahun}-${String(bulan).padStart(2, '0')}`, 'bulan', offset);
            } else {
                rentang = rentangPeriode(`${tahun}`, 'tahun', offset);
            }
            if (!rentang) return badRequest(res, 'Periode tidak valid.');
        }

        const scope = await scopeFor(req.user);
        const txAnd = [transaksiWhereFromScope(scope)];
        if (rentang) txAnd.push(filterTanggalBayar(rentang.dari, rentang.sampai));

        const [pestaList, transaksiList] = await Promise.all([
            prisma.pesta.findMany({
                where: pestaWhereFromScope(scope),
                orderBy: [{ tanggalAcara: 'desc' }, { id: 'desc' }],
            }),
            prisma.transaksi.findMany({
                where: {
                    status: 'LUNAS',
                    AND: txAnd,
                },
                include: { pesta: true },
            }),
        ]);

        const data = bangunRekapPesta({
            pestaList,
            transaksiList,
            kecamatan: req.query.kecamatan,
            q: req.query.q,
            dari: rentang ? rentang.dari : null,
            sampai: rentang ? rentang.sampai : null,
            tzOffsetMinutes: offset,
        });

        return res.json({ status: true, data });
    } catch (error) {
        return res.status(500).json({ status: false, message: 'Gagal memuat rekap pesta.', error: error.message });
    }
});

module.exports = router;
