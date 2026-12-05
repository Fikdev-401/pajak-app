-- Penugasan kecamatan untuk role OPD.
CREATE TABLE `user_wilayah` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `user_id` INTEGER NOT NULL,
    `kecamatan` VARCHAR(191) NOT NULL,
    `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    UNIQUE INDEX `user_wilayah_user_id_kecamatan_key`(`user_id`, `kecamatan`),
    INDEX `user_wilayah_kecamatan_idx`(`kecamatan`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `user_wilayah`
    ADD CONSTRAINT `user_wilayah_user_id_fkey`
    FOREIGN KEY (`user_id`) REFERENCES `User`(`id`)
    ON DELETE CASCADE ON UPDATE CASCADE;

-- Penautan akun pemilik pesta.
ALTER TABLE `pesta`
    ADD COLUMN `pemilik_user_id` INTEGER NULL;

CREATE INDEX `pesta_pemilik_user_id_idx` ON `pesta`(`pemilik_user_id`);

ALTER TABLE `pesta`
    ADD CONSTRAINT `pesta_pemilik_user_id_fkey`
    FOREIGN KEY (`pemilik_user_id`) REFERENCES `User`(`id`)
    ON DELETE SET NULL ON UPDATE CASCADE;
