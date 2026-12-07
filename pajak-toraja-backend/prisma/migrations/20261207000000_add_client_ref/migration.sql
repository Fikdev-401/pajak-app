-- Idempotency key untuk sinkronisasi offline-first.
-- Client mengirim clientRef (UUID) saat membuat data; retry tidak menggandakan data.

ALTER TABLE `pesta` ADD COLUMN `client_ref` VARCHAR(191) NULL;
CREATE UNIQUE INDEX `pesta_client_ref_key` ON `pesta`(`client_ref`);

ALTER TABLE `transaksi` ADD COLUMN `client_ref` VARCHAR(191) NULL;
CREATE UNIQUE INDEX `transaksi_client_ref_key` ON `transaksi`(`client_ref`);

ALTER TABLE `petua` ADD COLUMN `client_ref` VARCHAR(191) NULL;
CREATE UNIQUE INDEX `petua_client_ref_key` ON `petua`(`client_ref`);
