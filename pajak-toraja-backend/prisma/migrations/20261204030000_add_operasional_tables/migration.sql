-- CreateTable
CREATE TABLE `tarif_pajak` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `jenis_hewan` VARCHAR(191) NOT NULL,
    `nominal` INTEGER NOT NULL,
    `updated_by` INTEGER NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updated_at` DATETIME(3) NOT NULL,

    UNIQUE INDEX `tarif_pajak_jenis_hewan_key`(`jenis_hewan`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `pesta` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `nama_pesta` VARCHAR(191) NOT NULL,
    `tanggal_acara` DATETIME(3) NOT NULL,
    `nama_pemilik` VARCHAR(191) NOT NULL,
    `nik` VARCHAR(191) NOT NULL,
    `alamat` VARCHAR(191) NOT NULL,
    `no_hp` VARCHAR(191) NOT NULL,
    `kecamatan` VARCHAR(191) NOT NULL,
    `lembang` VARCHAR(191) NOT NULL,
    `no_surat_izin` VARCHAR(191) NOT NULL,
    `ditujukan_untuk` VARCHAR(191) NULL,
    `catatan` TEXT NULL,
    `created_by` INTEGER NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updated_at` DATETIME(3) NOT NULL,

    UNIQUE INDEX `pesta_no_surat_izin_key`(`no_surat_izin`),
    INDEX `pesta_tanggal_acara_idx`(`tanggal_acara`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `transaksi` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `kode_struk` VARCHAR(191) NOT NULL,
    `pesta_id` INTEGER NOT NULL,
    `petugas_id` INTEGER NOT NULL,
    `jenis_hewan` VARCHAR(191) NOT NULL,
    `nominal` INTEGER NOT NULL,
    `metode` VARCHAR(191) NOT NULL,
    `status` VARCHAR(191) NOT NULL DEFAULT 'PENDING',
    `paid_at` DATETIME(3) NULL,
    `void_reason` VARCHAR(191) NULL,
    `void_by` INTEGER NULL,
    `void_at` DATETIME(3) NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updated_at` DATETIME(3) NOT NULL,

    UNIQUE INDEX `transaksi_kode_struk_key`(`kode_struk`),
    INDEX `transaksi_status_idx`(`status`),
    INDEX `transaksi_created_at_idx`(`created_at`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable
CREATE TABLE `petua` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `nama_pesta` VARCHAR(191) NOT NULL,
    `tanggal_acara` DATETIME(3) NOT NULL,
    `jenis` VARCHAR(191) NOT NULL,
    `nominal` INTEGER NULL,
    `jenis_hewan` VARCHAR(191) NULL,
    `jumlah_hewan` INTEGER NULL,
    `nama_pemberi` VARCHAR(191) NOT NULL,
    `ditujukan_kepada` VARCHAR(191) NOT NULL,
    `catatan` TEXT NULL,
    `created_by` INTEGER NOT NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `petua_tanggal_acara_idx`(`tanggal_acara`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- AddForeignKey
ALTER TABLE `transaksi` ADD CONSTRAINT `transaksi_pesta_id_fkey` FOREIGN KEY (`pesta_id`) REFERENCES `pesta`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;
