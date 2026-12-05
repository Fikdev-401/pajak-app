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

Catatan: role yang valid untuk `PUT /api/admin/users/:id/role` adalah `CUSTOMER`, `ADMIN`, `MODERATOR`.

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
- `user@pajaktoraja.local` / `password123` (role CUSTOMER)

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

Base URL default:

- Android emulator: `http://10.0.2.2:3001/api`
- iOS simulator / desktop: `http://localhost:3001/api`

Untuk perangkat fisik atau URL lain, override saat run:

```bash
flutter run \
  --dart-define=API_BASE_URL=http://192.168.1.10:3001/api \
  --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
```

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
