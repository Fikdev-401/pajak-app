-- Role akun warga disederhanakan menjadi USER.
-- USER adalah pemilik pesta; kepemilikan ditentukan oleh pesta.pemilik_user_id,
-- bukan oleh role terpisah.
--
-- CUSTOMER (akun umum) dan PEMILIK_PESTA (pemilik pesta) lama digabung ke USER.

ALTER TABLE `User` MODIFY `role` VARCHAR(191) NOT NULL DEFAULT 'USER';

UPDATE `User`
SET `role` = 'USER'
WHERE UPPER(`role`) IN ('CUSTOMER', 'PEMILIK_PESTA');
