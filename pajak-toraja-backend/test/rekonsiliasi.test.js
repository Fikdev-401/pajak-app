const test = require('node:test');
const assert = require('node:assert/strict');

const { hitungRekonsiliasi } = require('../lib/rekonsiliasi');

const lunas = [{ id: 1, nominal: 50_000 }, { id: 2, nominal: 75_000 }];

test('kode unik dipisahkan dari pajak, bukan kelebihan bayar', () => {
    const hasil = hitungRekonsiliasi(lunas, [
        {
            id: 10,
            referenceId: 1,
            status: 'PAID',
            baseAmount: 50_000,
            uniqueCode: 7,
            totalAmount: 50_007,
            paidAt: '2026-12-04T02:00:00.000Z',
        },
        {
            id: 11,
            referenceId: 2,
            status: 'PAID',
            baseAmount: 75_000,
            uniqueCode: 3,
            totalAmount: 75_003,
            paidAt: '2026-12-04T03:00:00.000Z',
        },
    ]);

    assert.equal(hasil.totalPajakGateway, 125_000);
    assert.equal(hasil.totalKodeUnik, 10);
    assert.equal(hasil.totalDiterimaGateway, 125_010);
    assert.equal(hasil.selisih, 0);
    assert.equal(hasil.kelebihanBayar, 0);
    assert.equal(hasil.jumlahPembayaranGateway, 2);
    assert.equal(hasil.jumlahLunasTanpaGateway, 0);
});

test('percobaan pembayaran lama tidak dihitung dobel', () => {
    const hasil = hitungRekonsiliasi([lunas[0]], [
        {
            id: 20,
            referenceId: 1,
            status: 'PAID',
            baseAmount: 50_000,
            uniqueCode: 1,
            totalAmount: 50_001,
            paidAt: '2026-12-04T02:00:00.000Z',
        },
        {
            id: 21,
            referenceId: 1,
            status: 'PAID',
            baseAmount: 50_000,
            uniqueCode: 2,
            totalAmount: 50_002,
            paidAt: '2026-12-04T02:10:00.000Z',
        },
    ]);

    assert.equal(hasil.totalPajakGateway, 50_000);
    assert.equal(hasil.totalKodeUnik, 2);
    assert.equal(hasil.totalDiterimaGateway, 50_002);
    assert.equal(hasil.selisih, 0);
    assert.equal(hasil.jumlahPembayaranGateway, 1);
});

test('dana di luar pajak + kode unik ditandai kelebihan bayar', () => {
    const hasil = hitungRekonsiliasi([lunas[0]], [
        {
            id: 30,
            referenceId: 1,
            status: 'PAID',
            baseAmount: 50_000,
            uniqueCode: 5,
            totalAmount: 50_020,
            paidAt: '2026-12-04T02:00:00.000Z',
        },
    ]);

    assert.equal(hasil.selisih, 15);
    assert.equal(hasil.kelebihanBayar, 15);
});

test('transaksi tunai/manual tetap terhitung sebagai lunas tanpa gateway', () => {
    const hasil = hitungRekonsiliasi(lunas, []);

    assert.equal(hasil.totalDiterimaGateway, 0);
    assert.equal(hasil.jumlahPembayaranGateway, 0);
    assert.equal(hasil.jumlahLunasTanpaGateway, 2);
});
