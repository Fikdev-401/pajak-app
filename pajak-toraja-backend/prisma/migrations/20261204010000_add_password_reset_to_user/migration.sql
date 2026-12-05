-- AlterTable: alur lupa password
ALTER TABLE `User`
    ADD COLUMN `resetPasswordToken` VARCHAR(191) NULL,
    ADD COLUMN `resetPasswordExpires` DATETIME(3) NULL;

CREATE UNIQUE INDEX `User_resetPasswordToken_key` ON `User`(`resetPasswordToken`);
