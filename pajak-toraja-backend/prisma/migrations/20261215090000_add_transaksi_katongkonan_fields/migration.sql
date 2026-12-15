-- AlterTable: tambah field wajib pajak, tujuan, keperluan, keterangan, biaya admin, dan total bayar pada transaksi
ALTER TABLE `transaksi` ADD COLUMN `wajib_pajak_nama` VARCHAR(191) NULL,
    ADD COLUMN `wajib_pajak_alamat` TEXT NULL,
    ADD COLUMN `wajib_pajak_hp` VARCHAR(191) NULL,
    ADD COLUMN `yang_dituju` VARCHAR(191) NULL,
    ADD COLUMN `untuk_keperluan` VARCHAR(191) NULL,
    ADD COLUMN `keterangan` TEXT NULL,
    ADD COLUMN `biaya_admin` INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN `total_bayar` INTEGER NULL;
