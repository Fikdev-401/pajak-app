const test = require('node:test');
const assert = require('node:assert/strict');

const {
    staffProtect,
    reportProtect,
    adminOnly,
    writeProtect,
} = require('../middleware/staffProtect');

function jalankan(middleware, role) {
    let allowed = false;
    const req = { user: role ? { role } : null };
    const res = {
        statusCode: null,
        body: null,
        status(code) {
            this.statusCode = code;
            return this;
        },
        json(payload) {
            this.body = payload;
            return this;
        },
    };
    middleware(req, res, () => {
        allowed = true;
    });
    return { allowed, res };
}

test('pimpinan boleh membaca laporan', () => {
    const { allowed } = jalankan(reportProtect, 'PIMPINAN');
    assert.equal(allowed, true);
});

test('pimpinan tidak boleh membuat pesta/transaksi', () => {
    const { allowed, res } = jalankan(staffProtect, 'PIMPINAN');
    assert.equal(allowed, false);
    assert.equal(res.statusCode, 403);
});

test('customer ditolak dari laporan', () => {
    const { allowed, res } = jalankan(reportProtect, 'CUSTOMER');
    assert.equal(allowed, false);
    assert.equal(res.statusCode, 403);
});

test('petugas dan OPD boleh membaca laporan terbatas', () => {
    for (const role of ['PEMUNGUT', 'ADMIN', 'SUPER_ADMIN', 'OPD']) {
        assert.equal(jalankan(reportProtect, role).allowed, true, role);
    }
});

test('hanya admin yang boleh void', () => {
    assert.equal(jalankan(adminOnly, 'PIMPINAN').allowed, false);
    assert.equal(jalankan(adminOnly, 'ADMIN').allowed, true);
});

test('role baca-saja ditolak dari aksi tulis', () => {
    for (const role of ['PIMPINAN', 'OPD', 'PEMILIK_PESTA']) {
        assert.equal(jalankan(writeProtect, role).allowed, false, role);
    }
    for (const role of ['CUSTOMER', 'PEMUNGUT', 'ADMIN']) {
        assert.equal(jalankan(writeProtect, role).allowed, true, role);
    }
});
