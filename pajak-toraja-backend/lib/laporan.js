/**
 * Helper murni dan agregator laporan pemasukan pajak pesta.
 *
 * Semua batas periode (harian, bulanan, tahunan) dihitung memakai waktu
 * lokal perangkat (`offset` menit ke timur UTC, mis. WITA = 480) dan
 * memakai `paidAt` dengan fallback `createdAt`.
 */

const KATEGORI_PESTA = {
    RAMBU_SOLO: 'Rambu Solo',
    RAMBU_TUKA: 'Rambu Tuka',
};

const TANPA_KATEGORI = 'TANPA_KATEGORI';

const NAMA_BULAN = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
];

/** Mengembalikan kode kategori yang valid, atau null bila kosong/tidak dikenal. */
function kategoriDari(value) {
    const kode = String(value || '').trim().toUpperCase();
    return Object.prototype.hasOwnProperty.call(KATEGORI_PESTA, kode) ? kode : null;
}

/**
 * Offset zona waktu perangkat dalam menit ke timur UTC.
 * WITA = 480. Nilai di luar rentang wajar diabaikan agar data tidak kacau.
 */
function offsetMenit(value) {
    const raw =
        value && typeof value === 'object' && 'query' in value
            ? value.query && value.query.tz
            : value;
    if (raw === null || raw === undefined || raw === '') return 0;
    const nilai = Number(raw);
    if (!Number.isFinite(nilai) || Math.abs(nilai) > 14 * 60) return 0;
    const hasil = Math.trunc(nilai);
    return hasil === 0 ? 0 : hasil;
}

/** Tanggal lokal (Y-M-D) menjadi instant UTC. */
function lokalKeUtc(tahun, bulan, tanggal, offset = 0, akhirHari = false) {
    const jam = akhirHari ? 23 : 0;
    const menit = akhirHari ? 59 : 0;
    const detik = akhirHari ? 59 : 0;
    const ms = akhirHari ? 999 : 0;
    return new Date(
        Date.UTC(tahun, bulan, tanggal, jam, menit, detik, ms) - offset * 60000,
    );
}

/** Membaca `YYYY-MM-DD` sebagai tanggal lokal, bukan UTC. */
function parseTanggalLokal(value, offset = 0, akhirHari = false) {
    const cocok = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(value || '').trim());
    if (!cocok) return null;
    const tahun = Number(cocok[1]);
    const bulan = Number(cocok[2]) - 1;
    const tanggal = Number(cocok[3]);
    const hasil = lokalKeUtc(tahun, bulan, tanggal, offset, akhirHari);
    // Tolak tanggal yang "meluber", misal 2026-02-31.
    const cek = new Date(hasil.getTime() + offset * 60000);
    if (
        cek.getUTCFullYear() !== tahun ||
        cek.getUTCMonth() !== bulan ||
        cek.getUTCDate() !== tanggal
    ) {
        return null;
    }
    return hasil;
}

/** Komponen tanggal lokal dari sebuah instant UTC. */
function bagianLokal(date, offset = 0) {
    const instant = date instanceof Date ? date : new Date(date);
    const geser = new Date(instant.getTime() + offset * 60000);
    return {
        tahun: geser.getUTCFullYear(),
        bulan: geser.getUTCMonth(),
        tanggal: geser.getUTCDate(),
    };
}

function kunciPeriode(date, offset = 0, mode = 'bulan') {
    const { tahun, bulan } = bagianLokal(date, offset);
    return mode === 'tahun'
        ? String(tahun)
        : `${tahun}-${String(bulan + 1).padStart(2, '0')}`;
}

function labelPeriode(kunci, mode = 'bulan') {
    if (mode === 'tahun') return kunci;
    const [tahun, bulan] = String(kunci).split('-');
    return `${NAMA_BULAN[Number(bulan) - 1] || bulan} ${tahun}`;
}

/** Rentang UTC untuk satu kunci periode (2026-12 atau 2026). */
function rentangPeriode(kunci, mode = 'bulan', offset = 0) {
    if (mode === 'tahun') {
        if (!/^\d{4}$/.test(kunci)) return null;
        const tahun = Number(kunci);
        return {
            dari: lokalKeUtc(tahun, 0, 1, offset, false),
            sampai: lokalKeUtc(tahun, 11, 31, offset, true),
        };
    }
    const cocok = /^(\d{4})-(\d{2})$/.exec(kunci);
    if (!cocok) return null;
    const tahun = Number(cocok[1]);
    const bulan = Number(cocok[2]) - 1;
    if (bulan < 0 || bulan > 11) return null;
    return {
        dari: lokalKeUtc(tahun, bulan, 1, offset, false),
        sampai: lokalKeUtc(tahun, bulan + 1, 0, offset, true),
    };
}

/** Daftar kunci periode dari rentang lokal, supaya matriks tetap lengkap. */
function daftarKunciPeriode(dari, sampai, mode = 'bulan', offset = 0) {
    const awal = bagianLokal(dari, offset);
    const akhir = bagianLokal(sampai, offset);
    const hasil = [];
    if (mode === 'tahun') {
        for (let tahun = awal.tahun; tahun <= akhir.tahun && hasil.length < 120; tahun += 1) {
            hasil.push(String(tahun));
        }
        return hasil;
    }
    let tahun = awal.tahun;
    let bulan = awal.bulan;
    while ((tahun < akhir.tahun || (tahun === akhir.tahun && bulan <= akhir.bulan)) && hasil.length < 120) {
        hasil.push(`${tahun}-${String(bulan + 1).padStart(2, '0')}`);
        bulan += 1;
        if (bulan > 11) {
            bulan = 0;
            tahun += 1;
        }
    }
    return hasil;
}

/** Filter transaksi berdasarkan tanggal pembayaran, fallback tanggal dibuat. */
function filterTanggalBayar(dari, sampai) {
    return {
        OR: [
            { paidAt: { gte: dari, lte: sampai } },
            { paidAt: null, createdAt: { gte: dari, lte: sampai } },
        ],
    };
}

function tanggalBayar(item) {
    return (item && (item.paidAt || item.createdAt)) || null;
}

function tambahKe(map, kunci, nominal, jumlah = 1) {
    if (!map[kunci]) map[kunci] = { total: 0, jumlah: 0 };
    map[kunci].total += nominal;
    map[kunci].jumlah += jumlah;
}

function kategoriPestaAtauTanpa(pesta) {
    return kategoriDari(pesta && pesta.kategori) || TANPA_KATEGORI;
}

function namaPetugas(item) {
    const petugas = (item && item.petugas) || null;
    return {
        petugasId: item && item.petugasId,
        petugasNama: (petugas && (petugas.name || petugas.email)) || 'Petugas',
        petugasEmail: (petugas && petugas.email) || null,
    };
}

/**
 * Ringkasan transaksi satu acara.
 * Hanya transaksi LUNAS yang dijumlah ke nominal, perJenis, perMetode,
 * dan perPetugas; PENDING dan VOID hanya dihitung jumlahnya.
 */
function ringkasAcara(transaksi) {
    const daftar = Array.isArray(transaksi) ? transaksi : [];
    const perJenis = {};
    const perMetode = {};
    const petugasMap = new Map();
    let totalNominal = 0;
    let jumlahLunas = 0;
    let jumlahPending = 0;
    let jumlahVoid = 0;

    for (const item of daftar) {
        if (!item) continue;
        if (item.status === 'PENDING') {
            jumlahPending += 1;
            continue;
        }
        if (item.status === 'VOID') {
            jumlahVoid += 1;
            continue;
        }
        if (item.status !== 'LUNAS') continue;

        const nominal = Number(item.nominal) || 0;
        jumlahLunas += 1;
        totalNominal += nominal;
        tambahKe(perJenis, item.jenisHewan, nominal);
        tambahKe(perMetode, item.metode, nominal);

        const info = namaPetugas(item);
        const kunci = String(info.petugasId);
        if (!petugasMap.has(kunci)) {
            petugasMap.set(kunci, {
                petugasId: info.petugasId,
                nama: info.petugasNama,
                email: info.petugasEmail,
                total: 0,
                jumlah: 0,
            });
        }
        const baris = petugasMap.get(kunci);
        baris.total += nominal;
        baris.jumlah += 1;
    }

    return {
        totalNominal,
        jumlahLunas,
        jumlahPending,
        jumlahVoid,
        perJenis,
        perMetode,
        perPetugas: [...petugasMap.values()].sort((a, b) => b.total - a.total),
    };
}

/**
 * Membangun rekap pemasukan per bulan atau tahun berdasarkan tanggalBayar + offset.
 */
function bangunRekap({ transaksi, dari, sampai, mode = 'bulan', offset = 0 } = {}) {
    const modeNorm = String(mode || 'bulan').toLowerCase() === 'tahun' ? 'tahun' : 'bulan';
    const offsetNorm = offsetMenit(offset);
    const daftar = Array.isArray(transaksi) ? transaksi : [];

    const perKunci = new Map();
    if (dari && sampai) {
        for (const kunci of daftarKunciPeriode(dari, sampai, modeNorm, offsetNorm)) {
            perKunci.set(kunci, {
                key: kunci,
                label: labelPeriode(kunci, modeNorm),
                total: 0,
                jumlahTransaksi: 0,
                perKategori: {},
            });
        }
    }

    const total = { total: 0, jumlahTransaksi: 0, perKategori: {} };
    for (const item of daftar) {
        if (!item) continue;
        if (item.status && item.status !== 'LUNAS') continue;
        const tgl = tanggalBayar(item);
        if (!tgl) continue;

        const nominal = Number(item.nominal) || 0;
        const kunci = kunciPeriode(tgl, offsetNorm, modeNorm);
        if (!perKunci.has(kunci)) {
            perKunci.set(kunci, {
                key: kunci,
                label: labelPeriode(kunci, modeNorm),
                total: 0,
                jumlahTransaksi: 0,
                perKategori: {},
            });
        }
        const baris = perKunci.get(kunci);
        const kategori = kategoriPestaAtauTanpa(item.pesta);
        baris.total += nominal;
        baris.jumlahTransaksi += 1;
        tambahKe(baris.perKategori, kategori, nominal);

        total.total += nominal;
        total.jumlahTransaksi += 1;
        tambahKe(total.perKategori, kategori, nominal);
    }

    const periode = [...perKunci.values()].sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
    return { total, periode };
}

/**
 * Mengelompokkan pemasukan per acara (pesta.id), diurutkan dari total terbesar.
 */
function bangunRekapAcara(transaksi) {
    const daftar = Array.isArray(transaksi) ? transaksi : [];
    const acaraMap = new Map();
    let total = 0;

    for (const item of daftar) {
        if (!item) continue;
        if (item.status && item.status !== 'LUNAS') continue;
        const pesta = item.pesta;
        if (!pesta) continue;

        const nominal = Number(item.nominal) || 0;
        if (!acaraMap.has(pesta.id)) {
            const kategoriKode = kategoriDari(pesta.kategori);
            acaraMap.set(pesta.id, {
                pestaId: pesta.id,
                namaPesta: pesta.namaPesta,
                tanggalAcara: pesta.tanggalAcara,
                kategori: kategoriKode || TANPA_KATEGORI,
                kategoriLabel: KATEGORI_PESTA[kategoriKode] || 'Belum ditentukan',
                kecamatan: pesta.kecamatan,
                namaPemilik: pesta.namaPemilik,
                total: 0,
                jumlahTransaksi: 0,
            });
        }
        const baris = acaraMap.get(pesta.id);
        baris.total += nominal;
        baris.jumlahTransaksi += 1;
        total += nominal;
    }

    return {
        total,
        acara: [...acaraMap.values()].sort((a, b) => b.total - a.total),
    };
}

module.exports = {
    KATEGORI_PESTA,
    TANPA_KATEGORI,
    NAMA_BULAN,
    kategoriDari,
    offsetMenit,
    lokalKeUtc,
    parseTanggalLokal,
    bagianLokal,
    kunciPeriode,
    labelPeriode,
    rentangPeriode,
    daftarKunciPeriode,
    filterTanggalBayar,
    tanggalBayar,
    tambahKe,
    kategoriPestaAtauTanpa,
    namaPetugas,
    ringkasAcara,
    bangunRekap,
    bangunRekapAcara,
};
