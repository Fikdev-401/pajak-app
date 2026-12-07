-- AlterTable
ALTER TABLE `pesta` ADD COLUMN `kategori` VARCHAR(32) NULL;

-- CreateTable
CREATE TABLE `pesta_kategori_log` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `pesta_id` INTEGER NOT NULL,
    `dari` VARCHAR(32) NULL,
    `ke` VARCHAR(32) NOT NULL,
    `oleh` INTEGER NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `pesta_kategori_log_pesta_id_idx`(`pesta_id`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateIndex
CREATE INDEX `pesta_kategori_idx` ON `pesta`(`kategori`);

-- CreateIndex
CREATE INDEX `transaksi_petugas_id_idx` ON `transaksi`(`petugas_id`);

-- AddForeignKey
ALTER TABLE `pesta_kategori_log` ADD CONSTRAINT `pesta_kategori_log_pesta_id_fkey` FOREIGN KEY (`pesta_id`) REFERENCES `pesta`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `pesta_kategori_log` ADD CONSTRAINT `pesta_kategori_log_oleh_fkey` FOREIGN KEY (`oleh`) REFERENCES `User`(`id`) ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `transaksi` ADD CONSTRAINT `transaksi_petugas_id_fkey` FOREIGN KEY (`petugas_id`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;
