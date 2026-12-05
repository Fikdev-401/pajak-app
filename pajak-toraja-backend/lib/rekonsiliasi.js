/**
 * Rekonsiliasi pembayaran QRISGate untuk laporan.
 *
 * QRISGate menambahkan kode unik Rp 1–20 ke nominal pajak. Kode unik itu
 * bukan bagian dari pajak resmi dan bukan kelebihan bayar, jadi harus
 * dipisahkan dari `totalNominal` (pajak) dan dihitung sebagai penambah
 * total dana yang diterima.
 *
 * Satu transaksi bisa punya beberapa percobaan pembayaran; hanya percobaan
 * yang lunas (PAID) dan paling akhir yang dihitung, supaya tidak dobel.
 */

function waktuBayar(payment) {
    const time = payment.paidAt ? new Date(payment.paidAt).getTime() : 0;
    return Number.isNaN(time) ? 0 : time;
}

function lebihBaru(a, b) {
    const selisihWaktu = waktuBayar(a) - waktuBayar(b);
    if (selisihWaktu !== 0) return selisihWaktu > 0;
    return Number(a.id || 0) > Number(b.id || 0);
}

function pilihPembayaranTerakhir(payments) {
    const terpilih = new Map();
    for (const payment of payments) {
        if (!payment || !payment.referenceId) continue;
        const current = terpilih.get(payment.referenceId);
        if (!current || lebihBaru(payment, current)) {
            terpilih.set(payment.referenceId, payment);
        }
    }
    return terpilih;
}

function hitungRekonsiliasi(transaksiLunas, pembayaranLunas) {
    const terpilih = pilihPembayaranTerakhir(Array.isArray(pembayaranLunas) ? pembayaranLunas : []);
    const lunas = Array.isArray(transaksiLunas) ? transaksiLunas : [];

    let totalPajakGateway = 0;
    let totalKodeUnik = 0;
    let totalDiterimaGateway = 0;

    for (const payment of terpilih.values()) {
        const pajak = Number(payment.baseAmount) || 0;
        const kodeUnik = Number(payment.uniqueCode) || 0;
        const total = payment.totalAmount === null || payment.totalAmount === undefined
            ? pajak + kodeUnik
            : Number(payment.totalAmount) || 0;

        totalPajakGateway += pajak;
        totalKodeUnik += kodeUnik;
        totalDiterimaGateway += total;
    }

    // Positif berarti ada dana lebih di luar pajak + kode unik.
    const selisih = totalDiterimaGateway - totalPajakGateway - totalKodeUnik;

    return {
        totalPajakGateway,
        totalKodeUnik,
        totalDiterimaGateway,
        selisih,
        kelebihanBayar: Math.max(0, selisih),
        jumlahPembayaranGateway: terpilih.size,
        jumlahLunasTanpaGateway: Math.max(0, lunas.length - terpilih.size),
    };
}

module.exports = { hitungRekonsiliasi, pilihPembayaranTerakhir };
