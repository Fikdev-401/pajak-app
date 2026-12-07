# Pajak Toraja

Monorepo berisi:

- `pajak-toraja-backend/` — REST API Express + Prisma (MySQL) + JWT.
- `frontend/` — aplikasi Flutter (BLoC + Dio).

## Daftar endpoint backend

Semua endpoint berada di bawah prefix `/api` (lihat `pajak-toraja-backend/routes`).

| Method | Endpoint | Akses | Handler | Implementasi Flutter |
| --- | --- | --- | --- | --- |
| POST | `/api/auth/register` | publik | `AuthController.register` | `RegisterPage` → `AuthBloc` (`AuthRegisterRequested`) |
| POST | `/api/auth/login` | publik | `AuthController.login` | `LoginPage` → `AuthBloc` (`AuthLoginRequested`) |
| POST | `/api/auth/verify-email` | publik | `AuthController.verifyEmail` | `VerifyEmailPage` (`AuthRepository.verifyEmail`) |
| POST | `/api/auth/forgot-password` | publik | `AuthController.forgotPassword` | `ForgotPasswordPage` |
| POST | `/api/auth/reset-password` | publik | `AuthController.resetPassword` | `ResetPasswordPage` |
| POST | `/api/auth/google` | publik | `AuthController.googleLogin` | tombol Google di `LoginPage` → `AuthBloc` (`AuthGoogleRequested`) |
| POST | `/api/auth/logout` | publik | `AuthController.logout` | tombol keluar di `HomePage` → `AuthBloc` (`AuthLogoutRequested`) |
| GET | `/api/users/profile` | Bearer | `AuthController.getProfile` | `AuthBloc` saat start & `ProfileBloc` (`ProfileRequested`) |
| PUT | `/api/users/profile` | Bearer, multipart | `AuthController.updateProfile` | `EditProfilePage` & switch notifikasi di `ProfilePage` |
| PUT | `/api/users/email` | Bearer | `AuthController.changeEmail` | `ChangeEmailPage` |
| PUT | `/api/users/password` | Bearer | `AuthController.updatePassword` | `ChangePasswordPage` |
| GET | `/api/admin/users` | Bearer + role ADMIN | `AuthController.getAllUsers` | `AdminUsersPage` (`AdminUsersRequested`) |
| PUT | `/api/admin/users/:id/role` | Bearer + role ADMIN | `AuthController.updateRole` | menu peran di `AdminUsersPage` |
| PUT | `/api/pesta/:id/pemilik` | Bearer + petugas/admin | `routes/operasional.js` | detail pesta → **Tautkan pemilik pesta** |
| PUT | `/api/pesta/:id/kategori` | Bearer + petugas/admin | `routes/operasional.js` | detail pesta → **Ubah kategori pesta** |
| GET | `/api/laporan/acara/:pestaId` | Bearer + petugas/pimpinan/OPD | `routes/operasional.js` | tab **Laporan → Per Acara** |
| GET | `/api/laporan/rekap` | Bearer + petugas/pimpinan/OPD | `routes/operasional.js` | tab **Laporan → Rekap** |
| GET | `/api/laporan/rekap/acara` | Bearer + petugas/pimpinan/OPD | `routes/operasional.js` | drill-down periode rekap |

Catatan: role yang valid untuk `PUT /api/admin/users/:id/role` adalah `USER`,
`ADMIN`, `SUPER_ADMIN`, `PIMPINAN`, `OPD`, `PEMUNGUT`. Role lama `CUSTOMER`
dan `PEMILIK_PESTA` otomatis dipetakan ke `USER`.

## Laporan admin

- Kategori `RAMBU_SOLO` / `RAMBU_TUKA` disimpan di `pesta.kategori`. Pesta lama
  bernilai `NULL` dan ditampilkan sebagai **Belum ditentukan**.
- Pemasukan hanya menghitung transaksi `LUNAS`. `PENDING` dan `VOID` tampil
  terpisah dan tidak masuk total.
- Rekap memakai tanggal pembayaran (`paid_at`, fallback `created_at`) dan zona
  waktu perangkat yang dikirim lewat parameter `tz` (menit ke timur UTC).
- Satu acara dapat muncul di beberapa periode bila pembayarannya tersebar.
- Perubahan kategori dicatat di `pesta_kategori_log`.
- Laporan dihitung di server (online-only); ekspor PDF/XLSX dibuat di aplikasi.

## Mode offline-first (SQLite + outbox)

Frontend menyimpan cache data dan perubahan offline di SQLite, lalu
mengirimkannya otomatis ke MySQL saat kembali online.

Alur singkat:

1. **Baca** — repository memuat data dari cache SQLite. Saat online,
   `SyncService.ensureFresh()` menarik data terbaru dari API terlebih dahulu.
2. **Tulis saat online** — request langsung dikirim ke API. Bila sukses,
   respons di-*upsert* ke cache.
3. **Tulis saat offline** — data disimpan lokal (termasuk avatar sebagai BLOB
   di tabel `local_files`) dan dimasukkan ke tabel `outbox`.
4. **Kembali online** — `SyncService` mendorong outbox berurutan
   (pesta → transaksi → petua → tarif/profil/admin), lalu menarik ulang data.
   Retry aman karena backend memakai `clientRef` unik (idempotency key).

Tabel lokal utama: `users`, `pesta`, `transaksi`, `pembayaran`,
`tarif_pajak`, `petua`, `local_files`, `outbox`.

Catatan penting:

- Login, verifikasi email, lupa/reset password, ubah email, dan ubah kata sandi
  tetap **online-only**.
- Pembayaran QRIS tetap **online-only** dan membutuhkan transaksi yang sudah
  memiliki `server_id`. Transaksi offline tetap tersimpan dan bisa dibayar
  setelah tersinkron.
- Migration idempotency: `20261207000000_add_client_ref` menambahkan kolom
  `client_ref` unik pada `pesta`, `transaksi`, dan `petua`.
- Endpoint `POST /api/transaksi` menerima `pestaClientRef` sehingga transaksi
  offline dapat merujuk pesta yang baru tersinkron.

## Setup backend

```bash
cd pajak-toraja-backend
npm install

# 1. Siapkan environment
cp .env.example .env
#    lalu isi DATABASE_URL, JWT_SECRET, GOOGLE_CLIENT_ID, SMTP_*

# 2. Buat database MySQL (contoh)
#    CREATE DATABASE pajak_toraja;
#
#    Alternatif cepat dengan Docker (port 3307 agar tidak bentrok dengan MySQL lokal):
#    docker run -d --name pajak-toraja-mysql --restart unless-stopped \
#      -e MYSQL_ROOT_PASSWORD=pajak_local_pw -e MYSQL_DATABASE=pajak_toraja \
#      -p 127.0.0.1:3307:3306 mysql:8.4
#    lalu sesuaikan DATABASE_URL ke port 3307.

# 3. Terapkan migrasi & generate Prisma Client
npx prisma migrate deploy
npx prisma generate

# 4. Isi akun awal (opsional)
npm run seed

# 5. Jalankan server (http://localhost:3001)
npm start
```

Akun hasil seed:

- `admin@pajaktoraja.local` / `password123` (role ADMIN)
- `user@pajaktoraja.local` / `password123` (role USER)

### Yang dirapikan saat setup

Repo hasil clone ini memiliki ketidaksesuaian antara `prisma/schema.prisma` dan
`services/AuthService.js`, sehingga login/register selalu error:

- Kolom `password` diganti `passwordHash` (nullable, karena user Google tidak punya password).
- Ditambahkan `googleId`, `avatarUrl`, `phone`, `role`, `status`,
  `notificationUpdates`, `notificationOrders` yang dipakai controller/service.
- Ditambahkan model `Order` karena `getProfile` menghitung `totalSpent` dari tabel itu.
- `prisma/seed.js` ditulis ulang; versi lama memakai model yang tidak ada di repo ini.
- Perubahan skema ada di migrasi `20261204000000_align_user_with_auth_service`.

Jika database sudah berisi data dengan skema lama, jalankan `npx prisma migrate deploy`
(bukan `migrate reset`) agar data tidak terhapus.

## Uji endpoint dengan curl

Dengan server berjalan (`npm start`), jalankan:

```bash
cd pajak-toraja-backend
./scripts/smoke-test.sh                 # default http://127.0.0.1:3001/api
./scripts/smoke-test.sh http://IP:3001/api
```

Script menguji seluruh endpoint: auth (login/register/verify/google/logout),
profil (termasuk upload avatar), ganti email, ganti password, lupa password,
serta endpoint admin (termasuk otorisasi 403 untuk non-admin).

`POST /api/auth/forgot-password` mengembalikan `resetToken` di respons **hanya** jika
`NODE_ENV !== production` dan SMTP belum dikonfigurasi, supaya alur bisa diuji lokal.
Set `SMTP_EMAIL` dan `SMTP_PASSWORD` di `.env` untuk mengirim email sungguhan.

## Setup & menjalankan frontend

```bash
cd frontend
flutter pub get
```

Base URL diatur di `frontend/.env` (salin dari `.env.example` bila belum ada):

```bash
cd frontend
cp .env.example .env
```

```dotenv
# Umum (desktop / iOS / produksi)
API_BASE_URL=http://localhost:3001/api
# Khusus Android (emulator memakai 10.0.2.2)
API_BASE_URL_ANDROID=http://10.0.2.2:3001/api
GOOGLE_CLIENT_ID=
```

Nilai `API_BASE_URL_ANDROID`, `API_BASE_URL_IOS`, dan `API_BASE_URL_DESKTOP` (opsional)
menimpa `API_BASE_URL` untuk platform terkait. Untuk HP fisik, isi
`API_BASE_URL_ANDROID` dengan IP LAN mesin backend, mis. `http://192.168.1.10:3001/api`.

Nilai default bila `.env` kosong:

- Android emulator: `http://10.0.2.2:3001/api`
- iOS simulator / desktop: `http://localhost:3001/api`

Setelah mengubah `.env`, jalankan ulang (`flutter run`) atau rebuild APK agar nilai baru
terpakai. `--dart-define=API_BASE_URL=...` tetap didukung dan menimpa nilai `.env` bila
diperlukan.

`GOOGLE_CLIENT_ID` harus sama dengan `GOOGLE_CLIENT_ID` di `.env` backend (OAuth client
tipe *Web application*). Tanpa nilai ini tombol login Google akan menampilkan pesan
konfigurasi.

Tambahan untuk Google Sign-In di iOS: tambahkan URL scheme `REVERSED_CLIENT_ID` pada
`ios/Runner/Info.plist` sesuai OAuth client iOS Anda. Untuk Android, daftarkan SHA-1
keystore di Google Cloud Console.

## Struktur frontend

```
lib/
  core/        # config, Dio client, penyimpanan token, tema, validator
  data/        # model & repository (auth, user, admin)
  features/
    auth/      # AuthBloc + halaman login/register/verifikasi
    profile/   # ProfileBloc + halaman profil/edit/ubah password
    admin/     # AdminBloc + halaman kelola pengguna
  shared/      # widget bersama (avatar)
```

Alur state:

- `AuthBloc` menyimpan sesi (token di `shared_preferences`, divalidasi ulang lewat
  `GET /users/profile` saat aplikasi dibuka). Respons 401 dari endpoint terproteksi
  otomatis mengakhiri sesi.
- `ProfileBloc` menangani ambil/ubah profil dan ubah password.
- `AdminBloc` menangani daftar pengguna dan perubahan role (hanya tampil untuk ADMIN).
