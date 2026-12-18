const prisma = require('../db');

const ALL_DATA_ROLES = new Set([
    'ADMIN',
    'SUPER_ADMIN',
    'PEMUNGUT',
    'PIMPINAN',
    'ADMIN_BAPENDA',
    'PIMPINAN_BAPENDA',
    'BKAD',
    'SEKDA',
    'BUPATI',
    'WAKIL_BUPATI',
]);

// USER adalah warga/pemilik pesta. Kepemilikan pesta ditentukan oleh
// pesta.pemilikUserId, bukan oleh role terpisah.
// CUSTOMER dan PEMILIK_PESTA dipertahankan sebagai alias lama agar token/data
// yang belum dimigrasi tetap mendapat cakupan yang benar.
const OWNER_ROLES = new Set(['USER', 'CUSTOMER', 'PEMILIK_PESTA']);

function roleOf(user) {
    return String((user && user.role) || '').toUpperCase();
}

/**
 * Menentukan cakupan data seorang pengguna.
 * - ADMIN/SUPER_ADMIN/PEMUNGUT/PIMPINAN: semua data.
 * - OPD: hanya pesta di kecamatan yang ditugaskan.
 * - USER (termasuk alias lama): hanya pesta yang pemilikUserId-nya dia.
 * - Role tak dikenal: tidak pernah membuka seluruh data.
 */
async function scopeFor(user) {
    const role = roleOf(user);
    const userId = user && user.id;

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

    if (OWNER_ROLES.has(role)) {
        return { role, userId, all: false, owner: true, wilayah: [] };
    }

    if (ALL_DATA_ROLES.has(role)) {
        return { role, userId, all: true, owner: false, wilayah: [] };
    }

    return { role, userId, all: false, owner: true, wilayah: [] };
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
 * dilihat. Pemilik juga melihat petua yang ia catat sendiri, termasuk saat
 * pestanya belum ditautkan ke akunnya.
 */
async function petuaWhereFromScope(scope) {
    if (!scope || scope.all) return {};
    const pesta = await prisma.pesta.findMany({
        where: pestaWhereFromScope(scope),
        select: { namaPesta: true },
    });
    const names = [...new Set(pesta.map((item) => item.namaPesta))];
    if (scope.owner) {
        return {
            OR: [
                { createdBy: scope.userId },
                ...(names.length ? [{ namaPesta: { in: names } }] : []),
            ],
        };
    }
    return { namaPesta: { in: names } };
}

module.exports = {
    ALL_DATA_ROLES,
    OWNER_ROLES,
    scopeFor,
    pestaWhereFromScope,
    transaksiWhereFromScope,
    canAccessPesta,
    petuaWhereFromScope,
};
