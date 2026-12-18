const STAFF_ROLES = new Set(['ADMIN', 'SUPER_ADMIN', 'PEMUNGUT']);
const WEB_REPORT_ROLES = new Set([
    'ADMIN_BAPENDA',
    'PIMPINAN_BAPENDA',
    'BKAD',
    'SEKDA',
    'BUPATI',
    'WAKIL_BUPATI',
]);
const REPORT_ROLES = new Set([...STAFF_ROLES, 'PIMPINAN', 'OPD', ...WEB_REPORT_ROLES]);
// USER (warga/pemilik pesta) tetap boleh mencatat Petua'; yang dilarang
// menulis adalah role pengawasan seperti Pimpinan, OPD, dan 6 role web read-only.
const READ_ONLY_ROLES = new Set(['PIMPINAN', 'OPD', ...WEB_REPORT_ROLES]);

const staffProtect = (req, res, next) => {
    if (req.user && STAFF_ROLES.has(String(req.user.role).toUpperCase())) {
        return next();
    }
    return res.status(403).json({
        message: 'Akses ditolak. Hanya petugas yang dapat mengakses sumber daya ini.',
    });
};

/// Laporan boleh dibaca petugas dan pimpinan, tanpa memberi hak menulis.
const reportProtect = (req, res, next) => {
    if (req.user && REPORT_ROLES.has(String(req.user.role).toUpperCase())) {
        return next();
    }
    return res.status(403).json({
        message: 'Akses ditolak. Laporan hanya dapat dilihat petugas dan pimpinan.',
    });
};

/// Menolak role yang hanya boleh membaca dari aksi tulis.
const writeProtect = (req, res, next) => {
    const role = String(req.user && req.user.role).toUpperCase();
    if (!READ_ONLY_ROLES.has(role)) return next();
    return res.status(403).json({
        message: 'Akses ditolak. Peran Anda hanya dapat melihat data.',
    });
};

const adminOnly = (req, res, next) => {
    const role = String(req.user && req.user.role).toUpperCase();
    if (role === 'ADMIN' || role === 'SUPER_ADMIN') return next();
    return res.status(403).json({ message: 'Akses ditolak. Hanya admin yang diizinkan.' });
};

const webReportProtect = reportProtect;

module.exports = {
    staffProtect,
    adminOnly,
    reportProtect,
    webReportProtect,
    writeProtect,
    STAFF_ROLES,
    WEB_REPORT_ROLES,
    REPORT_ROLES,
    READ_ONLY_ROLES,
};
