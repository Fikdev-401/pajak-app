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

function teksTerisi(value) {
    if (value === null || value === undefined) return '';
    return String(value).trim();
}

function kunciKecamatan(value) {
    return teksTerisi(value).toLowerCase();
}

function bangunPetaKecamatan(daftarPesta) {
    const map = new Map();
    for (const pesta of daftarPesta) {
        const nama = teksTerisi(pesta && pesta.kecamatan);
        if (!nama) continue;
        const kunci = nama.toLowerCase();
        if (!map.has(kunci)) map.set(kunci, nama);
    }
    const list = [...map.values()].sort((a, b) => a.localeCompare(b, 'id'));
    return { map, list };
}

function pilihKecamatan(kecamatan, kecamatanMap) {
    const trimmed = teksTerisi(kecamatan);
    if (!trimmed) return null;
    return kecamatanMap.get(trimmed.toLowerCase()) || trimmed;
}

function parseBatasTanggal(value, offset = 0, akhirHari = false) {
    if (!value) return null;
    if (value instanceof Date) {
        return Number.isNaN(value.getTime()) ? null : value;
    }
    const teks = teksTerisi(value);
    if (!teks) return null;
    if (/^\d{4}-\d{2}-\d{2}$/.test(teks)) {
        return parseTanggalLokal(teks, offset, akhirHari);
    }
    const parsed = new Date(teks);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
}

function dalamRentangBayar(item, dariDate, sampaiDate) {
    if (!dariDate && !sampaiDate) return true;
    const tgl = tanggalBayar(item);
    if (!tgl) return true;
    const instant = tgl instanceof Date ? tgl : new Date(tgl);
    if (Number.isNaN(instant.getTime())) return true;
    if (dariDate && instant < dariDate) return false;
    if (sampaiDate && instant > sampaiDate) return false;
    return true;
}

function labelJenisTangkeanSura(jenisHewan) {
    const kode = teksTerisi(jenisHewan).toUpperCase();
    if (kode === 'KERBAU') return 'Kerbau';
    if (kode === 'BABI') return 'Babi';
    return teksTerisi(jenisHewan) || '-';
}

function ringkasJenisHewanSet(jenisSet) {
    const hasKerbau = jenisSet.has('KERBAU');
    const hasBabi = jenisSet.has('BABI');
    if (hasKerbau && hasBabi) return 'Kerbau & Babi';
    if (hasKerbau) return 'Kerbau';
    if (hasBabi) return 'Babi';
    if (jenisSet.size > 0) return [...jenisSet].map(labelJenisTangkeanSura).join(' & ');
    return '-';
}

function ambilTarif(tarifMap, jenisUpper, jenisAsli) {
    if (!tarifMap) return undefined;
    if (tarifMap instanceof Map) {
        return tarifMap.has(jenisUpper) ? tarifMap.get(jenisUpper) : tarifMap.get(jenisAsli);
    }
    return tarifMap[jenisUpper] !== undefined ? tarifMap[jenisUpper] : tarifMap[jenisAsli];
}

function waktuMs(val) {
    if (!val) return Number.POSITIVE_INFINITY;
    const t = val instanceof Date ? val.getTime() : new Date(val).getTime();
    return Number.isNaN(t) ? Number.POSITIVE_INFINITY : t;
}

function bandingUrutTanggal(tglA, idA, tglB, idB) {
    const msA = waktuMs(tglA);
    const msB = waktuMs(tglB);
    if (msA !== msB) return msA < msB ? -1 : 1;
    return (Number(idA) || 0) - (Number(idB) || 0);
}

/**
 * Membangun rekap penerimaan pajak per kecamatan, dikelompokkan per pesta (LUNAS).
 */
function bangunRekapKecamatan({
    pestaList,
    transaksiList,
    kecamatan,
    dari,
    sampai,
    tzOffsetMinutes = 0,
} = {}) {
    const offset = offsetMenit(tzOffsetMinutes);
    const dariDate = parseBatasTanggal(dari, offset, false);
    const sampaiDate = parseBatasTanggal(sampai, offset, true);
    const daftarPesta = Array.isArray(pestaList) ? pestaList : [];
    const daftarTransaksi = Array.isArray(transaksiList) ? transaksiList : [];

    const pestaById = new Map();
    for (const p of daftarPesta) {
        if (p && p.id != null) pestaById.set(p.id, p);
    }
    for (const tx of daftarTransaksi) {
        if (tx && tx.pesta && tx.pesta.id != null && !pestaById.has(tx.pesta.id)) {
            pestaById.set(tx.pesta.id, tx.pesta);
        }
    }

    const { map: kecamatanMap, list: kecamatanList } = bangunPetaKecamatan(pestaById.values());
    const selectedKecamatan = pilihKecamatan(kecamatan, kecamatanMap);
    const filterKecKey = selectedKecamatan ? kunciKecamatan(selectedKecamatan) : '';

    const grupPesta = new Map();
    let kerbauCount = 0;
    let kerbauNominal = 0;
    let babiCount = 0;
    let babiNominal = 0;

    for (const tx of daftarTransaksi) {
        if (!tx) continue;
        if (tx.status && tx.status !== 'LUNAS') continue;
        if (!dalamRentangBayar(tx, dariDate, sampaiDate)) continue;

        const pestaId = tx.pestaId ?? (tx.pesta && tx.pesta.id);
        const pesta = (pestaId != null ? pestaById.get(pestaId) : null) || tx.pesta || null;
        if (!pesta) continue;

        if (filterKecKey && kunciKecamatan(pesta.kecamatan) !== filterKecKey) continue;

        const key = pesta.id != null ? pesta.id : pestaId;
        if (!grupPesta.has(key)) {
            const kategoriKode = kategoriDari(pesta.kategori);
            grupPesta.set(key, {
                pestaId: key,
                tanggal: pesta.tanggalAcara || tanggalBayar(tx) || null,
                namaPesta: teksTerisi(pesta.namaPesta) || '-',
                kategori: kategoriKode || TANPA_KATEGORI,
                kategoriLabel: KATEGORI_PESTA[kategoriKode] || 'Belum ditentukan',
                kecamatan: teksTerisi(pesta.kecamatan) || '-',
                jenisSet: new Set(),
                kerbauCount: 0,
                kerbauNominal: 0,
                babiCount: 0,
                babiNominal: 0,
                nilaiPajak: 0,
                jumlahTransaksi: 0,
                keterangan: teksTerisi(pesta.catatan) || 'Adat',
            });
        }

        const baris = grupPesta.get(key);
        const nominal = Number(tx.nominal) || 0;
        const jenisUpper = teksTerisi(tx.jenisHewan).toUpperCase();

        baris.nilaiPajak += nominal;
        baris.jumlahTransaksi += 1;
        if (jenisUpper) baris.jenisSet.add(jenisUpper);

        if (jenisUpper === 'KERBAU') {
            baris.kerbauCount += 1;
            baris.kerbauNominal += nominal;
            kerbauCount += 1;
            kerbauNominal += nominal;
        } else if (jenisUpper === 'BABI') {
            baris.babiCount += 1;
            baris.babiNominal += nominal;
            babiCount += 1;
            babiNominal += nominal;
        }
    }

    const urut = [...grupPesta.values()].sort((a, b) =>
        bandingUrutTanggal(a.tanggal, a.pestaId, b.tanggal, b.pestaId),
    );

    let rambuSoloPesta = 0;
    let rambuSoloNominal = 0;
    let rambuTukaPesta = 0;
    let rambuTukaNominal = 0;
    let kerbauPesta = 0;
    let babiPesta = 0;
    let totalPenerimaan = 0;

    const items = urut.map((entry, idx) => {
        if (entry.kerbauCount > 0) kerbauPesta += 1;
        if (entry.babiCount > 0) babiPesta += 1;
        totalPenerimaan += entry.nilaiPajak;

        const katKode = kategoriDari(entry.kategori);
        const isKerbauDominan = entry.kerbauCount > 0 && entry.kerbauNominal >= entry.babiNominal;
        if (katKode === 'RAMBU_SOLO' || (!katKode && isKerbauDominan)) {
            rambuSoloPesta += 1;
            rambuSoloNominal += entry.nilaiPajak;
        } else if (katKode === 'RAMBU_TUKA') {
            rambuTukaPesta += 1;
            rambuTukaNominal += entry.nilaiPajak;
        }

        return {
            no: idx + 1,
            pestaId: entry.pestaId,
            tanggal: entry.tanggal,
            namaPesta: entry.namaPesta,
            kategori: entry.kategori,
            kategoriLabel: entry.kategoriLabel,
            kecamatan: entry.kecamatan,
            jenisTangkeanSura: ringkasJenisHewanSet(entry.jenisSet),
            nilaiPajak: entry.nilaiPajak,
            jumlahTransaksi: entry.jumlahTransaksi,
            keterangan: entry.keterangan,
        };
    });

    return {
        kecamatanList,
        selectedKecamatan,
        dari: dariDate ? dariDate.toISOString() : dari || null,
        sampai: sampaiDate ? sampaiDate.toISOString() : sampai || null,
        tzOffsetMinutes: offset,
        ringkasan: {
            rambuSoloPesta,
            rambuSoloNominal,
            rambuTukaPesta,
            rambuTukaNominal,
            kerbauCount,
            kerbauPesta,
            kerbauNominal,
            babiCount,
            babiPesta,
            babiNominal,
            totalPesta: items.length,
            totalPenerimaan,
        },
        items,
    };
}

/**
 * Membangun daftar transaksi LUNAS per penyetor (wajib pajak) dengan tarif dan biaya admin.
 */
function bangunRekapPenyetor({
    transaksiList,
    tarifMap,
    kecamatan,
    dari,
    sampai,
    tzOffsetMinutes = 0,
} = {}) {
    const offset = offsetMenit(tzOffsetMinutes);
    const dariDate = parseBatasTanggal(dari, offset, false);
    const sampaiDate = parseBatasTanggal(sampai, offset, true);
    const daftarTransaksi = Array.isArray(transaksiList) ? transaksiList : [];

    const pestaDariTx = daftarTransaksi.map((tx) => tx && tx.pesta).filter(Boolean);
    const { map: kecamatanMap, list: kecamatanList } = bangunPetaKecamatan(pestaDariTx);
    const selectedKecamatan = pilihKecamatan(kecamatan, kecamatanMap);
    const filterKecKey = selectedKecamatan ? kunciKecamatan(selectedKecamatan) : '';

    const tersaring = [];
    for (const tx of daftarTransaksi) {
        if (!tx) continue;
        if (tx.status && tx.status !== 'LUNAS') continue;
        if (!dalamRentangBayar(tx, dariDate, sampaiDate)) continue;
        if (filterKecKey && kunciKecamatan(tx.pesta && tx.pesta.kecamatan) !== filterKecKey) continue;
        tersaring.push(tx);
    }

    tersaring.sort((a, b) => bandingUrutTanggal(tanggalBayar(a), a.id, tanggalBayar(b), b.id));

    const kerbauTarifRaw = ambilTarif(tarifMap, 'KERBAU', 'kerbau');
    const babiTarifRaw = ambilTarif(tarifMap, 'BABI', 'babi');
    const kerbauTarif =
        kerbauTarifRaw !== undefined && kerbauTarifRaw !== null ? Number(kerbauTarifRaw) || 0 : 0;
    const babiTarif =
        babiTarifRaw !== undefined && babiTarifRaw !== null ? Number(babiTarifRaw) || 0 : 0;

    let kerbauCount = 0;
    let kerbauTotal = 0;
    let babiCount = 0;
    let babiTotal = 0;
    let totalPenerimaan = 0;
    let totalBiayaAdmin = 0;
    let totalBayarSemua = 0;

    const items = tersaring.map((tx, idx) => {
        const jenisUpper = teksTerisi(tx.jenisHewan).toUpperCase();
        const nilaiPajak = Number(tx.nominal) || 0;
        const tarifRaw = ambilTarif(tarifMap, jenisUpper, tx.jenisHewan);
        const tarifPajak =
            tarifRaw !== undefined && tarifRaw !== null && Number.isFinite(Number(tarifRaw))
                ? Number(tarifRaw)
                : nilaiPajak;
        const biayaAdmin =
            tx.biayaAdmin !== undefined && tx.biayaAdmin !== null ? Number(tx.biayaAdmin) || 0 : 0;
        const totalBayar =
            tx.totalBayar !== undefined && tx.totalBayar !== null
                ? Number(tx.totalBayar) || 0
                : nilaiPajak + biayaAdmin;

        const namaPenyetor =
            teksTerisi(tx.wajibPajakNama) ||
            teksTerisi(tx.pesta && tx.pesta.namaPemilik) ||
            '-';

        const katKode = kategoriDari(tx.pesta && tx.pesta.kategori);
        const fallbackKeterangan =
            katKode === 'RAMBU_SOLO'
                ? "Rambu Solo'"
                : katKode === 'RAMBU_TUKA'
                  ? 'Rambu Tuka'
                  : 'Adat';
        const keterangan = teksTerisi(tx.keterangan) || fallbackKeterangan;

        if (jenisUpper === 'KERBAU') {
            kerbauCount += 1;
            kerbauTotal += nilaiPajak;
        } else if (jenisUpper === 'BABI') {
            babiCount += 1;
            babiTotal += nilaiPajak;
        }

        totalPenerimaan += nilaiPajak;
        totalBiayaAdmin += biayaAdmin;
        totalBayarSemua += totalBayar;

        return {
            no: idx + 1,
            transaksiId: tx.id,
            kodeStruk: tx.kodeStruk || '-',
            tanggal: tanggalBayar(tx),
            namaPenyetor,
            jenisTangkeanSura: labelJenisTangkeanSura(tx.jenisHewan),
            tarifPajak,
            nilaiPajak,
            biayaAdmin,
            totalBayar,
            keterangan,
            namaPesta: teksTerisi(tx.pesta && tx.pesta.namaPesta) || '-',
            kecamatan: teksTerisi(tx.pesta && tx.pesta.kecamatan) || '-',
        };
    });

    return {
        kecamatanList,
        selectedKecamatan,
        dari: dariDate ? dariDate.toISOString() : dari || null,
        sampai: sampaiDate ? sampaiDate.toISOString() : sampai || null,
        tzOffsetMinutes: offset,
        ringkasan: {
            kerbauCount,
            kerbauTarif,
            kerbauTotal,
            babiCount,
            babiTarif,
            babiTotal,
            totalTransaksi: items.length,
            totalPenerimaan,
            totalBiayaAdmin,
            totalBayarSemua,
        },
        items,
    };
}

/**
 * Membangun rekap penerimaan per kelurahan/lembang (transaksi LUNAS) pada periode bulan/tahun.
 */
function bangunRekapKelurahan({
    transaksiList,
    bulan,
    tahun,
    kecamatan,
    kelurahan,
    dari,
    sampai,
    tzOffsetMinutes = 0,
} = {}) {
    const offset = offsetMenit(tzOffsetMinutes);
    const dariDate = parseBatasTanggal(dari, offset, false);
    const sampaiDate = parseBatasTanggal(sampai, offset, true);
    const daftarTransaksi = Array.isArray(transaksiList) ? transaksiList : [];

    const pestaDariTx = daftarTransaksi.map((tx) => tx && tx.pesta).filter(Boolean);
    const { map: kecamatanMap } = bangunPetaKecamatan(pestaDariTx);
    const selectedKecamatan = pilihKecamatan(kecamatan, kecamatanMap);
    const filterKecKey = selectedKecamatan ? kunciKecamatan(selectedKecamatan) : '';

    const kelurahanMap = new Map();
    for (const tx of daftarTransaksi) {
        if (!tx || (tx.status && tx.status !== 'LUNAS')) continue;
        if (!dalamRentangBayar(tx, dariDate, sampaiDate)) continue;
        if (filterKecKey && kunciKecamatan(tx.pesta && tx.pesta.kecamatan) !== filterKecKey) continue;
        const nama = teksTerisi(tx.pesta && tx.pesta.lembang);
        if (!nama) continue;
        const kunci = nama.toLowerCase();
        if (!kelurahanMap.has(kunci)) kelurahanMap.set(kunci, nama);
    }
    const availableKelurahan = [...kelurahanMap.values()].sort((a, b) => a.localeCompare(b, 'id'));
    const selectedKelurahan = pilihKecamatan(kelurahan, kelurahanMap);
    const filterKelKey = selectedKelurahan ? kunciKecamatan(selectedKelurahan) : '';

    const tersaring = [];
    for (const tx of daftarTransaksi) {
        if (!tx) continue;
        if (tx.status && tx.status !== 'LUNAS') continue;
        if (!dalamRentangBayar(tx, dariDate, sampaiDate)) continue;
        if (filterKecKey && kunciKecamatan(tx.pesta && tx.pesta.kecamatan) !== filterKecKey) continue;
        if (filterKelKey && kunciKecamatan(tx.pesta && tx.pesta.lembang) !== filterKelKey) continue;
        tersaring.push(tx);
    }

    tersaring.sort((a, b) => bandingUrutTanggal(tanggalBayar(a), a.id, tanggalBayar(b), b.id));

    let rambuTukaCount = 0;
    let rambuSoloCount = 0;
    let kerbauCount = 0;
    let kerbauTotal = 0;
    let babiCount = 0;
    let babiTotal = 0;
    let totalPenerimaan = 0;

    const items = tersaring.map((tx, idx) => {
        const jenisUpper = teksTerisi(tx.jenisHewan).toUpperCase();
        const nilaiPajak = Number(tx.nominal) || 0;
        const katKode = kategoriDari(tx.pesta && tx.pesta.kategori);
        const fallbackKeterangan =
            katKode === 'RAMBU_SOLO'
                ? "Rambu Solo'"
                : katKode === 'RAMBU_TUKA'
                  ? 'Rambu Tuka'
                  : 'Adat';

        if (katKode === 'RAMBU_TUKA') rambuTukaCount += 1;
        else if (katKode === 'RAMBU_SOLO') rambuSoloCount += 1;

        if (jenisUpper === 'KERBAU') {
            kerbauCount += 1;
            kerbauTotal += nilaiPajak;
        } else if (jenisUpper === 'BABI') {
            babiCount += 1;
            babiTotal += nilaiPajak;
        }
        totalPenerimaan += nilaiPajak;

        return {
            no: idx + 1,
            tanggal: tanggalBayar(tx),
            namaPesta: teksTerisi(tx.pesta && tx.pesta.namaPesta) || '-',
            namaWajibPajak:
                teksTerisi(tx.wajibPajakNama) ||
                teksTerisi(tx.pesta && tx.pesta.namaPemilik) ||
                '-',
            jenisHewan: labelJenisTangkeanSura(tx.jenisHewan),
            nilaiPajak,
            yangDituju:
                teksTerisi(tx.yangDituju) ||
                teksTerisi(tx.pesta && tx.pesta.ditujukanUntuk) ||
                '-',
            keterangan: teksTerisi(tx.keterangan) || fallbackKeterangan,
            kelurahan: teksTerisi(tx.pesta && tx.pesta.lembang) || '-',
            kecamatan: teksTerisi(tx.pesta && tx.pesta.kecamatan) || '-',
        };
    });

    return {
        periode: { bulan, tahun },
        filter: {
            kecamatan: selectedKecamatan,
            kelurahan: selectedKelurahan,
        },
        availableKelurahan,
        ringkasan: {
            jumlahPenyetor: items.length,
            rambuTukaCount,
            rambuSoloCount,
            kerbauCount,
            kerbauTotal,
            babiCount,
            babiTotal,
            totalPenerimaan,
        },
        items,
    };
}

/**
 * Membangun rekap transaksi LUNAS per pesta.
 */
function bangunRekapPesta({
    pestaList,
    transaksiList,
    kecamatan,
    q,
    dari,
    sampai,
    tzOffsetMinutes = 0,
} = {}) {
    const offset = offsetMenit(tzOffsetMinutes);
    const dariDate = parseBatasTanggal(dari, offset, false);
    const sampaiDate = parseBatasTanggal(sampai, offset, true);
    const hasPeriodeFilter = Boolean(dariDate || sampaiDate);
    const daftarPesta = Array.isArray(pestaList) ? pestaList : [];
    const daftarTransaksi = Array.isArray(transaksiList) ? transaksiList : [];

    const filterKecKey = kunciKecamatan(kecamatan);
    const qLower = teksTerisi(q).toLowerCase();

    const matchesPestaFilter = (p) => {
        if (!p) return false;
        if (filterKecKey && kunciKecamatan(p.kecamatan) !== filterKecKey) return false;
        if (qLower) {
            const haystacks = [
                p.namaPesta,
                p.namaPemilik,
                p.alamatPesta,
                p.alamat,
                p.lembang,
                p.kecamatan,
                p.noSuratIzin,
            ];
            if (!haystacks.some((val) => teksTerisi(val).toLowerCase().includes(qLower))) {
                return false;
            }
        }
        return true;
    };

    const grupPesta = new Map();
    const ensureEntry = (p) => {
        if (!p || p.id == null) return null;
        if (!grupPesta.has(p.id)) {
            grupPesta.set(p.id, {
                id: p.id,
                namaPesta: teksTerisi(p.namaPesta) || '-',
                kategori: kategoriDari(p.kategori) || TANPA_KATEGORI,
                tanggalAcara: p.tanggalAcara || null,
                tanggalSelesai: p.tanggalSelesai || null,
                namaPemilik: teksTerisi(p.namaPemilik) || '-',
                alamatPesta: teksTerisi(p.alamatPesta) || teksTerisi(p.alamat) || '-',
                lembang: teksTerisi(p.lembang) || '-',
                kecamatan: teksTerisi(p.kecamatan) || '-',
                jumlahTransaksi: 0,
                kerbauCount: 0,
                babiCount: 0,
                totalNominal: 0,
                totalBiayaAdmin: 0,
                totalPenerimaan: 0,
            });
        }
        return grupPesta.get(p.id);
    };

    if (!hasPeriodeFilter) {
        for (const p of daftarPesta) {
            if (matchesPestaFilter(p)) ensureEntry(p);
        }
    }

    const pestaById = new Map();
    for (const p of daftarPesta) {
        if (p && p.id != null) pestaById.set(p.id, p);
    }

    for (const tx of daftarTransaksi) {
        if (!tx) continue;
        if (tx.status && tx.status !== 'LUNAS') continue;
        if (!dalamRentangBayar(tx, dariDate, sampaiDate)) continue;

        const pestaId = tx.pestaId ?? (tx.pesta && tx.pesta.id);
        const pesta = (pestaId != null ? pestaById.get(pestaId) : null) || tx.pesta || null;
        if (!matchesPestaFilter(pesta)) continue;

        const entry = ensureEntry(pesta);
        if (!entry) continue;

        const jenisUpper = teksTerisi(tx.jenisHewan).toUpperCase();
        const nominal = Number(tx.nominal) || 0;
        const biayaAdmin =
            tx.biayaAdmin !== undefined && tx.biayaAdmin !== null ? Number(tx.biayaAdmin) || 0 : 0;
        const totalBayar =
            tx.totalBayar !== undefined && tx.totalBayar !== null
                ? Number(tx.totalBayar) || 0
                : nominal + biayaAdmin;

        entry.jumlahTransaksi += 1;
        if (jenisUpper === 'KERBAU') entry.kerbauCount += 1;
        else if (jenisUpper === 'BABI') entry.babiCount += 1;
        entry.totalNominal += nominal;
        entry.totalBiayaAdmin += biayaAdmin;
        entry.totalPenerimaan += totalBayar;
    }

    const items = [...grupPesta.values()].sort((a, b) =>
        bandingUrutTanggal(b.tanggalAcara, b.id, a.tanggalAcara, a.id),
    );

    const ringkasan = {
        totalPesta: items.length,
        totalTransaksi: 0,
        kerbauCount: 0,
        babiCount: 0,
        totalNominal: 0,
        totalBiayaAdmin: 0,
        totalPenerimaan: 0,
    };

    for (const item of items) {
        ringkasan.totalTransaksi += item.jumlahTransaksi;
        ringkasan.kerbauCount += item.kerbauCount;
        ringkasan.babiCount += item.babiCount;
        ringkasan.totalNominal += item.totalNominal;
        ringkasan.totalBiayaAdmin += item.totalBiayaAdmin;
        ringkasan.totalPenerimaan += item.totalPenerimaan;
    }

    return {
        ringkasan,
        items,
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
    bangunRekapKecamatan,
    bangunRekapPenyetor,
    bangunRekapKelurahan,
    bangunRekapPesta,
};
