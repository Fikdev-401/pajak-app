-- NIK pemilik pesta dibuat opsional.
-- Nilai lama tetap tersimpan; data baru boleh tanpa NIK.

ALTER TABLE `pesta` MODIFY `nik` VARCHAR(191) NULL;
