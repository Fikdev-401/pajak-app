const prisma = require('../db');

const ALL_DATA_ROLES = new Set(['ADMIN', 'SUPER_ADMIN', 'PEMUNGUT', 'PIMPINAN']);

function roleOf(user) {
    return String((user && user.role) || '').toUpperCase();
}

/**
 * Menentukan cakupan data seorang pengguna.
 * - ADMIN/SUPER_ADMIN/PEMUNGUT/PIMPINAN: semua data.
 * - OPD: hanya pesta di kecamatan yang ditugaskan.
 * - PEMILIK_PESTA: hanya pesta yang pemilikUserId-nya dia.
 * - CUSTOMER: tidak diubah (tetap seperti sebelumnya).
 */
async function scopeFor(user) {
    const role = roleOf(user);
    const userId = user && user.id;
    if (!ALL_DATA_ROLES.has(role) && role !== 'OPD' && role !== 'PEMILIK_PESTA') {
        return { role, userId, all: true, wilayah: [], owner: false };
    }
    if (role === 'OPD') {
        const rows = await prisma.userWilayah.findMany({
            where: { userId },
            select: { kecamatan: true },
            orderBy: { kecamatan: 'asc' },
        });
        return {
            role,
            userId,
            all: false,
            owner: false,
            wilayah: rows.map((row) => row.kecamatan),
        };
    }
    if (role === 'PEMILIK_PESTA') {
        return { role, userId, all: false, owner: true, wilayah: [] };
    }
    return { role, userId, all: true, owner: false, wilayah: [] };
}

function pestaWhereFromScope(scope) {
    if (!scope || scope.all) return {};
    if (scope.role === 'OPD') {
        return { kecamatan: { in: scope.wilayah } };
    }
    if (scope.owner) {
        return { pemilikUserId: scope.userId };
    }
    return {};
}

/** Filter untuk model Transaksi (relasi `pesta`). */
function transaksiWhereFromScope(scope) {
    if (!scope || scope.all) return {};
    if (scope.role === 'OPD') {
        return { pesta: { is: { kecamatan: { in: scope.wilayah } } } };
    }
    if (scope.owner) {
        return { pesta: { is: { pemilikUserId: scope.userId } } };
    }
    return {};
}

function canAccessPesta(scope, pesta) {
    if (!scope || scope.all) return true;
    if (!pesta) return false;
    if (scope.role === 'OPD') {
        return scope.wilayah.includes(pesta.kecamatan);
    }
    if (scope.owner) {
        return pesta.pemilikUserId === scope.userId;
    }
    return true;
}

/**
 * Petua belum punya relasi pesta, jadi filter memakai nama pesta yang boleh
 * dilihat. Untuk data baru, nama pesta berasal dari pesta yang sah.
 */
async function petuaWhereFromScope(scope) {
    if (!scope || scope.all) return {};
    const pesta = await prisma.pesta.findMany({
        where: pestaWhereFromScope(scope),
        select: { namaPesta: true },
    });
    const names = [...new Set(pesta.map((item) => item.namaPesta))];
    return { namaPesta: { in: names } };
}

module.exports = {
    ALL_DATA_ROLES,
    scopeFor,
    pestaWhereFromScope,
    transaksiWhereFromScope,
    canAccessPesta,
    petuaWhereFromScope,
};
