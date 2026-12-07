const test = require('node:test');
const assert = require('node:assert/strict');

const {
    TANPA_KATEGORI,
    kategoriDari,
    kategoriPestaAtauTanpa,
    offsetMenit,
    parseTanggalLokal,
    kunciPeriode,
    ringkasAcara,
    bangunRekap,
    bangunRekapAcara,
} = require('../lib/laporan');

test('kategoriDari dan kategoriPestaAtauTanpa memvalidasi kode kategori secara case-insensitive', () => {
    assert.equal(kategoriDari('RAMBU_SOLO'), 'RAMBU_SOLO');
    assert.equal(kategoriDari(' rambu_tuka '), 'RAMBU_TUKA');
    assert.equal(kategoriDari(''), null);
    assert.equal(kategoriDari(null), null);
    assert.equal(kategoriDari('LAINNYA'), null);

    assert.equal(kategoriPestaAtauTanpa({ kategori: 'rambu_solo' }), 'RAMBU_SOLO');
    assert.equal(kategoriPestaAtauTanpa({ kategori: 'RAMBU_TUKA' }), 'RAMBU_TUKA');
    assert.equal(kategoriPestaAtauTanpa({ kategori: null }), TANPA_KATEGORI);
    assert.equal(kategoriPestaAtauTanpa({ kategori: '' }), TANPA_KATEGORI);
    assert.equal(kategoriPestaAtauTanpa({ kategori: 'TAK_DIKENAL' }), TANPA_KATEGORI);
    assert.equal(kategoriPestaAtauTanpa(null), TANPA_KATEGORI);
});

test('offsetMenit menerima nilai valid dan mengabaikan nilai di luar rentang atau NaN', () => {
    assert.equal(offsetMenit('+480'), 480);
    assert.equal(offsetMenit(480), 480);
    assert.equal(offsetMenit('0'), 0);
    assert.equal(offsetMenit(0), 0);
    assert.equal(offsetMenit('-0'), 0);
    assert.equal(offsetMenit('-300'), -300);
    assert.equal(offsetMenit({ query: { tz: '+480' } }), 480);

    assert.equal(offsetMenit('abc'), 0);
    assert.equal(offsetMenit(Number.NaN), 0);
    assert.equal(offsetMenit(undefined), 0);
    assert.equal(offsetMenit(null), 0);
    assert.equal(offsetMenit(900), 0);
    assert.equal(offsetMenit(-900), 0);
});

test('parseTanggalLokal menerima tanggal valid dan menolak tanggal yang meluber', () => {
    const wita = 480;
    const awal = parseTanggalLokal('2026-12-01', wita, false);
    const akhir = parseTanggalLokal('2026-12-01', wita, true);

    assert.equal(awal.toISOString(), '2026-11-30T16:00:00.000Z');
    assert.equal(akhir.toISOString(), '2026-12-01T15:59:59.999Z');

    assert.equal(parseTanggalLokal('2026-02-31', wita, false), null);
    assert.equal(parseTanggalLokal('2026-04-31', wita, false), null);
    assert.equal(parseTanggalLokal('2026-13-01', wita, false), null);
    assert.equal(parseTanggalLokal('01-12-2026', wita, false), null);
    assert.equal(parseTanggalLokal('', wita, false), null);
});

test('batas bulan mengikuti zona waktu: 2026-11-30T17:00Z masuk Desember pada WITA dan November pada UTC', () => {
    const paidAt = new Date('2026-11-30T17:00:00.000Z');
    assert.equal(kunciPeriode(paidAt, 480, 'bulan'), '2026-12');
    assert.equal(kunciPeriode(paidAt, 0, 'bulan'), '2026-11');

    const transaksi = [
        {
            nominal: 250_000,
            status: 'LUNAS',
            paidAt,
            createdAt: new Date('2026-11-29T00:00:00.000Z'),
            pesta: { id: 1, kategori: 'RAMBU_SOLO' },
        },
    ];

    const dariWita = parseTanggalLokal('2026-11-01', 480, false);
    const sampaiWita = parseTanggalLokal('2026-12-31', 480, true);
    const rekapWita = bangunRekap({ transaksi, dari: dariWita, sampai: sampaiWita, mode: 'bulan', offset: 480 });
    assert.equal(rekapWita.periode.find((p) => p.key === '2026-11').total, 0);
    assert.equal(rekapWita.periode.find((p) => p.key === '2026-12').total, 250_000);

    const dariUtc = parseTanggalLokal('2026-11-01', 0, false);
    const sampaiUtc = parseTanggalLokal('2026-12-31', 0, true);
    const rekapUtc = bangunRekap({ transaksi, dari: dariUtc, sampai: sampaiUtc, mode: 'bulan', offset: 0 });
    assert.equal(rekapUtc.periode.find((p) => p.key === '2026-11').total, 250_000);
    assert.equal(rekapUtc.periode.find((p) => p.key === '2026-12').total, 0);
});

test('bangunRekap fallback ke createdAt saat paidAt null', () => {
    const dari = parseTanggalLokal('2026-11-01', 480, false);
    const sampai = parseTanggalLokal('2026-12-31', 480, true);
    const rekap = bangunRekap({
        transaksi: [
            {
                nominal: 100_000,
                status: 'LUNAS',
                paidAt: null,
                createdAt: new Date('2026-12-05T02:00:00.000Z'),
                pesta: { id: 2, kategori: 'RAMBU_TUKA' },
            },
        ],
        dari,
        sampai,
        mode: 'bulan',
        offset: 480,
    });

    assert.equal(rekap.total.total, 100_000);
    assert.equal(rekap.periode.find((p) => p.key === '2026-12').total, 100_000);
    assert.equal(rekap.periode.find((p) => p.key === '2026-12').perKategori.RAMBU_TUKA.total, 100_000);
});

test('satu acara lintas bulan terpecah per bulan pembayaran di bangunRekap dan digabung per pesta di bangunRekapAcara', () => {
    const pestaLintasBulan = {
        id: 10,
        namaPesta: 'Pesta Ne Tandi',
        tanggalAcara: new Date('2026-11-28T00:00:00.000Z'),
        kategori: 'RAMBU_SOLO',
        kecamatan: 'Makale',
        namaPemilik: 'Keluarga Tandi',
    };
    const pestaLain = {
        id: 11,
        namaPesta: 'Pesta Rantepao',
        tanggalAcara: new Date('2026-12-02T00:00:00.000Z'),
        kategori: null,
        kecamatan: 'Rantepao',
        namaPemilik: 'Keluarga Buntu',
    };

    const transaksi = [
        {
            nominal: 150_000,
            status: 'LUNAS',
            paidAt: new Date('2026-11-28T04:00:00.000Z'),
            createdAt: new Date('2026-11-28T04:00:00.000Z'),
            pesta: pestaLintasBulan,
        },
        {
            nominal: 200_000,
            status: 'LUNAS',
            paidAt: new Date('2026-12-01T04:00:00.000Z'),
            createdAt: new Date('2026-12-01T04:00:00.000Z'),
            pesta: pestaLintasBulan,
        },
        {
            nominal: 500_000,
            status: 'LUNAS',
            paidAt: new Date('2026-12-02T04:00:00.000Z'),
            createdAt: new Date('2026-12-02T04:00:00.000Z'),
            pesta: pestaLain,
        },
    ];

    const dari = parseTanggalLokal('2026-11-01', 480, false);
    const sampai = parseTanggalLokal('2026-12-31', 480, true);
    const rekap = bangunRekap({ transaksi, dari, sampai, mode: 'bulan', offset: 480 });

    assert.equal(rekap.total.total, 850_000);
    assert.equal(rekap.total.jumlahTransaksi, 3);
    assert.equal(rekap.periode.find((p) => p.key === '2026-11').total, 150_000);
    assert.equal(rekap.periode.find((p) => p.key === '2026-11').jumlahTransaksi, 1);
    assert.equal(rekap.periode.find((p) => p.key === '2026-12').total, 700_000);
    assert.equal(rekap.periode.find((p) => p.key === '2026-12').jumlahTransaksi, 2);

    const rekapAcara = bangunRekapAcara(transaksi);
    assert.equal(rekapAcara.total, 850_000);
    assert.equal(rekapAcara.acara.length, 2);
    assert.equal(rekapAcara.acara[0].pestaId, 11);
    assert.equal(rekapAcara.acara[0].total, 500_000);
    assert.equal(rekapAcara.acara[0].kategori, TANPA_KATEGORI);
    assert.equal(rekapAcara.acara[1].pestaId, 10);
    assert.equal(rekapAcara.acara[1].total, 350_000);
    assert.equal(rekapAcara.acara[1].jumlahTransaksi, 2);
});

test('ringkasAcara hanya menjumlah LUNAS, menghitung PENDING/VOID terpisah, dan menyertakan ADMIN/SUPER_ADMIN di perPetugas', () => {
    const ringkasan = ringkasAcara([
        {
            nominal: 200_000,
            jenisHewan: 'KERBAU',
            metode: 'TUNAI',
            status: 'LUNAS',
            petugasId: 1,
            petugas: { id: 1, name: 'Admin Satu', email: 'admin@toraja.id', role: 'ADMIN' },
        },
        {
            nominal: 300_000,
            jenisHewan: 'KERBAU',
            metode: 'QRIS',
            status: 'LUNAS',
            petugasId: 2,
            petugas: { id: 2, name: 'Super Admin', email: 'super@toraja.id', role: 'SUPER_ADMIN' },
        },
        {
            nominal: 100_000,
            jenisHewan: 'BABI',
            metode: 'TUNAI',
            status: 'LUNAS',
            petugasId: 3,
            petugas: { id: 3, name: 'Pemungut Lapangan', email: 'pemungut@toraja.id', role: 'PEMUNGUT' },
        },
        {
            nominal: 400_000,
            jenisHewan: 'KERBAU',
            metode: 'QRIS',
            status: 'PENDING',
            petugasId: 3,
            petugas: { id: 3, name: 'Pemungut Lapangan', email: 'pemungut@toraja.id', role: 'PEMUNGUT' },
        },
        {
            nominal: 500_000,
            jenisHewan: 'BABI',
            metode: 'TUNAI',
            status: 'VOID',
            petugasId: 1,
            petugas: { id: 1, name: 'Admin Satu', email: 'admin@toraja.id', role: 'ADMIN' },
        },
    ]);

    assert.equal(ringkasan.totalNominal, 600_000);
    assert.equal(ringkasan.jumlahLunas, 3);
    assert.equal(ringkasan.jumlahPending, 1);
    assert.equal(ringkasan.jumlahVoid, 1);
    assert.deepEqual(ringkasan.perJenis, {
        KERBAU: { total: 500_000, jumlah: 2 },
        BABI: { total: 100_000, jumlah: 1 },
    });
    assert.deepEqual(ringkasan.perMetode, {
        TUNAI: { total: 300_000, jumlah: 2 },
        QRIS: { total: 300_000, jumlah: 1 },
    });
    assert.deepEqual(ringkasan.perPetugas, [
        { petugasId: 2, nama: 'Super Admin', email: 'super@toraja.id', total: 300_000, jumlah: 1 },
        { petugasId: 1, nama: 'Admin Satu', email: 'admin@toraja.id', total: 200_000, jumlah: 1 },
        { petugasId: 3, nama: 'Pemungut Lapangan', email: 'pemungut@toraja.id', total: 100_000, jumlah: 1 },
    ]);
});
