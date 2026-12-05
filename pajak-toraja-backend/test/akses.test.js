const test = require('node:test');
const assert = require('node:assert/strict');

const {
    canAccessPesta,
    pestaWhereFromScope,
    transaksiWhereFromScope,
} = require('../lib/akses');

const pestaMakale = { id: 1, kecamatan: 'Makale', pemilikUserId: 7 };
const pestaRantepao = { id: 2, kecamatan: 'Rantepao', pemilikUserId: 8 };

test('OPD hanya boleh melihat pesta di kecamatan tugasnya', () => {
    const scope = {
        role: 'OPD',
        userId: 10,
        all: false,
        owner: false,
        wilayah: ['Makale'],
    };

    assert.equal(canAccessPesta(scope, pestaMakale), true);
    assert.equal(canAccessPesta(scope, pestaRantepao), false);
    assert.deepEqual(pestaWhereFromScope(scope), {
        kecamatan: { in: ['Makale'] },
    });
    assert.deepEqual(transaksiWhereFromScope(scope), {
        pesta: { is: { kecamatan: { in: ['Makale'] } } },
    });
});

test('OPD tanpa wilayah tidak melihat data apa pun', () => {
    const scope = { role: 'OPD', userId: 10, all: false, wilayah: [] };
    assert.equal(canAccessPesta(scope, pestaMakale), false);
    assert.deepEqual(pestaWhereFromScope(scope), { kecamatan: { in: [] } });
});

test('pemilik pesta hanya melihat pesta miliknya', () => {
    const scope = {
        role: 'PEMILIK_PESTA',
        userId: 7,
        all: false,
        owner: true,
        wilayah: [],
    };

    assert.equal(canAccessPesta(scope, pestaMakale), true);
    assert.equal(canAccessPesta(scope, pestaRantepao), false);
    assert.deepEqual(pestaWhereFromScope(scope), { pemilikUserId: 7 });
    assert.deepEqual(transaksiWhereFromScope(scope), {
        pesta: { is: { pemilikUserId: 7 } },
    });
});

test('pimpinan dan petugas tetap melihat semua data', () => {
    for (const scope of [
        { role: 'PIMPINAN', userId: 1, all: true },
        { role: 'PEMUNGUT', userId: 2, all: true },
    ]) {
        assert.equal(canAccessPesta(scope, pestaMakale), true);
        assert.equal(canAccessPesta(scope, pestaRantepao), true);
        assert.deepEqual(pestaWhereFromScope(scope), {});
        assert.deepEqual(transaksiWhereFromScope(scope), {});
    }
});
