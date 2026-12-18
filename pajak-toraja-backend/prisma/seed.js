const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');
const prisma = new PrismaClient();

const DEMO_PASSWORD = 'password123';
const WEB_REPORT_PASSWORD = 'PajakToraja2026!';

async function upsertUser({ name, email, role }, passwordHash, rawPassword = DEMO_PASSWORD) {
    const user = await prisma.user.upsert({
        where: { email },
        update: { name, passwordHash, role, isVerified: true, status: 'ACTIVE' },
        create: { name, email, passwordHash, role, isVerified: true, status: 'ACTIVE' },
    });

    console.log(`User siap: ${user.email} / ${rawPassword} (role: ${user.role})`);
    return user;
}

async function main() {
    const passwordHash = await bcrypt.hash(DEMO_PASSWORD, 10);

    const superAdmin = await upsertUser(
        { name: 'Super Admin LJI', email: 'superadmin@pajaktoraja.local', role: 'SUPER_ADMIN' },
        passwordHash,
    );
    await upsertUser(
        { name: 'Admin Pajak Toraja', email: 'admin@pajaktoraja.local', role: 'ADMIN' },
        passwordHash,
    );
    await upsertUser(
        { name: 'Pimpinan LJI', email: 'pimpinan@pajaktoraja.local', role: 'PIMPINAN' },
        passwordHash,
    );
    await upsertUser(
        { name: 'OPD Terkait', email: 'opd@pajaktoraja.local', role: 'OPD' },
        passwordHash,
    );
    const petugas = await upsertUser(
        { name: 'Petugas Pemungut', email: 'petugas@pajaktoraja.local', role: 'PEMUNGUT' },
        passwordHash,
    );
    const pemilik = await upsertUser(
        { name: 'Pemilik Pesta Demo', email: 'pemilik@pajaktoraja.local', role: 'USER' },
        passwordHash,
    );
    await upsertUser(
        { name: 'User Demo', email: 'user@pajaktoraja.local', role: 'USER' },
        passwordHash,
    );

    const webReportPasswordHash = await bcrypt.hash(WEB_REPORT_PASSWORD, 10);
    const webReportAccounts = [
        { name: 'Admin Dinas BAPENDA', email: 'bapenda@pajak-toraja.go.id', role: 'ADMIN_BAPENDA' },
        { name: 'Pimpinan BAPENDA', email: 'pimpinan.bapenda@pajak-toraja.go.id', role: 'PIMPINAN_BAPENDA' },
        { name: 'Badan Keuangan Daerah (BKAD)', email: 'bkad@pajak-toraja.go.id', role: 'BKAD' },
        { name: 'Sekretaris Daerah (SEKDA)', email: 'sekda@pajak-toraja.go.id', role: 'SEKDA' },
        { name: 'Bupati Tana Toraja', email: 'bupati@pajak-toraja.go.id', role: 'BUPATI' },
        { name: 'Wakil Bupati Tana Toraja', email: 'wabup@pajak-toraja.go.id', role: 'WAKIL_BUPATI' },
    ];
    for (const account of webReportAccounts) {
        await upsertUser(account, webReportPasswordHash, WEB_REPORT_PASSWORD);
    }

    // Tarif contoh — silakan ubah lewat halaman Tarif.
    const tarifKerbau = await prisma.tarifPajak.upsert({
        where: { jenisHewan: 'KERBAU' },
        update: { nominal: 50000, updatedBy: superAdmin.id },
        create: { jenisHewan: 'KERBAU', nominal: 50000, updatedBy: superAdmin.id },
    });
    const tarifBabi = await prisma.tarifPajak.upsert({
        where: { jenisHewan: 'BABI' },
        update: { nominal: 25000, updatedBy: superAdmin.id },
        create: { jenisHewan: 'BABI', nominal: 25000, updatedBy: superAdmin.id },
    });
    console.log(`Tarif: KERBAU ${tarifKerbau.nominal}, BABI ${tarifBabi.nominal}`);

    const pestaRante = await prisma.pesta.upsert({
        where: { noSuratIzin: '001/LJI/XII/2026' },
        update: { kategori: 'RAMBU_SOLO' },
        create: {
            namaPesta: "Rambu Solo' Keluarga Rante",
            kategori: 'RAMBU_SOLO',
            tanggalAcara: new Date('2026-12-10T02:00:00.000Z'),
            namaPemilik: 'Yohanes Rante',
            nik: '7301010101010001',
            alamat: 'Lembang Rinding, Kecamatan Mengkendek',
            noHp: '081234567801',
            kecamatan: 'Mengkendek',
            lembang: 'Rinding',
            noSuratIzin: '001/LJI/XII/2026',
            ditujukanUntuk: 'Gereja dan keluarga',
            catatan: 'Dua kerbau untuk keluarga inti.',
            createdBy: petugas.id,
        },
    });

    const pestaBuntu = await prisma.pesta.upsert({
        where: { noSuratIzin: '002/LJI/XII/2026' },
        update: { kategori: 'RAMBU_TUKA' },
        create: {
            namaPesta: 'Pesta Syukur Lembang Buntu',
            kategori: 'RAMBU_TUKA',
            tanggalAcara: new Date('2026-12-12T03:00:00.000Z'),
            namaPemilik: 'Maria Toding',
            nik: '7301020202020002',
            alamat: 'Lembang Buntu, Kecamatan Sesean',
            noHp: '081234567802',
            kecamatan: 'Sesean',
            lembang: 'Buntu',
            noSuratIzin: '002/LJI/XII/2026',
            ditujukanUntuk: 'Keluarga',
            createdBy: petugas.id,
        },
    });

    const pestaSampe = await prisma.pesta.upsert({
        where: { noSuratIzin: '003/LJI/XII/2026' },
        update: { kategori: 'RAMBU_SOLO' },
        create: {
            namaPesta: 'Pemakaman Keluarga Sampe',
            kategori: 'RAMBU_SOLO',
            tanggalAcara: new Date('2026-12-15T01:00:00.000Z'),
            namaPemilik: 'Yuliana Sampe',
            nik: '7301030303030003',
            alamat: 'Lembang Sangalla, Kecamatan Sangalla',
            noHp: '081234567803',
            kecamatan: 'Sangalla',
            lembang: 'Sangalla',
            noSuratIzin: '003/LJI/XII/2026',
            ditujukanUntuk: 'Tamu dan keluarga',
            createdBy: petugas.id,
        },
    });

    const transaksiDemo = [
        {
            kodeStruk: 'TRX-20261210-A001',
            pestaId: pestaRante.id,
            jenisHewan: 'KERBAU',
            nominal: tarifKerbau.nominal,
            metode: 'TUNAI',
            status: 'LUNAS',
            paidAt: new Date('2026-12-10T02:15:00.000Z'),
        },
        {
            kodeStruk: 'TRX-20261210-A002',
            pestaId: pestaRante.id,
            jenisHewan: 'KERBAU',
            nominal: tarifKerbau.nominal,
            metode: 'TRANSFER',
            status: 'LUNAS',
            paidAt: new Date('2026-12-10T03:10:00.000Z'),
        },
        {
            kodeStruk: 'TRX-20261212-B001',
            pestaId: pestaBuntu.id,
            jenisHewan: 'BABI',
            nominal: tarifBabi.nominal,
            metode: 'QRIS',
            status: 'PENDING',
            paidAt: null,
        },
        {
            kodeStruk: 'TRX-20261215-C001',
            pestaId: pestaSampe.id,
            jenisHewan: 'BABI',
            nominal: tarifBabi.nominal,
            metode: 'DANA',
            status: 'VOID',
            paidAt: null,
            voidReason: 'Data pesta ganda, transaksi diulang.',
            voidBy: superAdmin.id,
            voidAt: new Date('2026-12-15T02:00:00.000Z'),
        },
    ];

    for (const item of transaksiDemo) {
        const transaksi = await prisma.transaksi.upsert({
            where: { kodeStruk: item.kodeStruk },
            update: {
                status: item.status,
                paidAt: item.paidAt,
                voidReason: item.voidReason ?? null,
                voidBy: item.voidBy ?? null,
                voidAt: item.voidAt ?? null,
            },
            create: { ...item, petugasId: petugas.id },
        });
        console.log(`Transaksi: ${transaksi.kodeStruk} (${transaksi.status})`);
    }

    const namaPestaDemo = ['Pesta Syukur Lembang Buntu', "Rambu Solo' Keluarga Rante"];
    await prisma.petua.deleteMany({ where: { namaPesta: { in: namaPestaDemo } } });

    await prisma.petua.createMany({
        data: [
            {
                namaPesta: "Rambu Solo' Keluarga Rante",
                tanggalAcara: pestaRante.tanggalAcara,
                jenis: 'UANG',
                nominal: 500000,
                namaPemberi: 'Keluarga Toding',
                ditujukanKepada: 'Keluarga Rante',
                catatan: 'Diserahkan saat malam pertama.',
                createdBy: pemilik.id,
            },
            {
                namaPesta: 'Pesta Syukur Lembang Buntu',
                tanggalAcara: pestaBuntu.tanggalAcara,
                jenis: 'HEWAN',
                jenisHewan: 'BABI',
                jumlahHewan: 1,
                namaPemberi: 'Keluarga Sesean',
                ditujukanKepada: 'Maria Toding',
                createdBy: petugas.id,
            },
            {
                namaPesta: 'Pesta Syukur Lembang Buntu',
                tanggalAcara: pestaBuntu.tanggalAcara,
                jenis: 'UANG',
                nominal: 250000,
                namaPemberi: 'Bapak Yohanes',
                ditujukanKepada: 'Panitia pesta',
                createdBy: pemilik.id,
            },
        ],
    });

    console.log(`Petua': ${namaPestaDemo.length} pesta demo`);
    console.log('\nSeeding completed! Semua akun memakai password: ' + DEMO_PASSWORD);
}

main()
    .catch((e) => {
        console.error(e);
        process.exit(1);
    })
    .finally(async () => {
        await prisma.$disconnect();
    });
