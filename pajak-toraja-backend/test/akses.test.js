const test = require('node:test');
const assert = require('node:assert/strict');

const {
    canAccessPesta,
    pestaWhereFromScope,
    transaksiWhereFromScope,
    scopeFor,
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

test('user (pemilik pesta) hanya melihat pesta miliknya', () => {
    const scope = {
        role: 'USER',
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

test('scopeFor menjadikan USER sebagai pemilik pesta', async () => {
    const scope = await scopeFor({ id: 7, role: 'USER' });
    assert.equal(scope.all, false);
    assert.equal(scope.owner, true);
});

test('alias lama CUSTOMER dan PEMILIK_PESTA tetap menjadi pemilik pesta', async () => {
    for (const role of ['CUSTOMER', 'PEMILIK_PESTA']) {
        const scope = await scopeFor({ id: 9, role });
        assert.equal(scope.all, false, role);
        assert.equal(scope.owner, true, role);
        assert.deepEqual(pestaWhereFromScope(scope), { pemilikUserId: 9 });
    }
});

test('role tak dikenal tidak membuka seluruh data', async () => {
    const scope = await scopeFor({ id: 11, role: 'ROLE_ASING' });
    assert.equal(scope.all, false);
    assert.equal(scope.owner, true);
    assert.deepEqual(pestaWhereFromScope(scope), { pemilikUserId: 11 });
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
