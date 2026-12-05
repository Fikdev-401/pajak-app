-- Align `User` with services/AuthService.js (password -> passwordHash, tambahan kolom profil)
ALTER TABLE `User` CHANGE COLUMN `password` `passwordHash` VARCHAR(191) NULL;

ALTER TABLE `User`
    ADD COLUMN `googleId` VARCHAR(191) NULL,
    ADD COLUMN `avatarUrl` VARCHAR(191) NULL,
    ADD COLUMN `phone` VARCHAR(191) NULL,
    ADD COLUMN `role` VARCHAR(191) NOT NULL DEFAULT 'CUSTOMER',
    ADD COLUMN `status` VARCHAR(191) NOT NULL DEFAULT 'ACTIVE',
    ADD COLUMN `notificationUpdates` BOOLEAN NOT NULL DEFAULT true,
    ADD COLUMN `notificationOrders` BOOLEAN NOT NULL DEFAULT true;

CREATE UNIQUE INDEX `User_googleId_key` ON `User`(`googleId`);

-- CreateTable: dipakai AuthService.getProfile untuk menghitung totalSpent
CREATE TABLE `Order` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `userId` INTEGER NOT NULL,
    `totalAmount` DECIMAL(12, 2) NOT NULL DEFAULT 0,
    `paymentStatus` VARCHAR(191) NOT NULL DEFAULT 'PENDING',
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `updatedAt` DATETIME(3) NOT NULL,

    INDEX `Order_userId_idx`(`userId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `Order` ADD CONSTRAINT `Order_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `User`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;
