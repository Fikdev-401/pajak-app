-- AlterTable
ALTER TABLE `transaksi` ADD COLUMN `gateway_ref` VARCHAR(191) NULL;

-- CreateIndex
CREATE INDEX `transaksi_gateway_ref_idx` ON `transaksi`(`gateway_ref`);
