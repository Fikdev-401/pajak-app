# Userflow per Role — Pajak Potong Hewan

Dokumen ini memetakan alur nyata di aplikasi (Flutter + API saat ini), bukan hanya rencana di `spesifikasi-pajak-potong-hewan.md`. Perbedaan antara rencana dan implementasi dicatat di bagian akhir.

## 1. Peran dan status implementasi

| Role | Status di kode | Tampilan utama |
|---|---|---|
| `USER` | Berjalan | Beranda, Pesta miliknya, Petua', Profil |
| `PEMUNGUT` | Berjalan | + Transaksi, buat pesta/transaksi, laporan |
| `ADMIN` | Berjalan | + Tarif, void transaksi, kelola pengguna |
| `SUPER_ADMIN` | Berjalan (sama dengan ADMIN) | Sama dengan Admin |
| `PIMPINAN` | Berjalan (read-only) | Dashboard metrik + Laporan, tanpa aksi tulis |
| `OPD` | Berjalan (read-only per kecamatan) | Pesta/transaksi/laporan sesuai wilayah tugas |

Semua akun baru hasil registrasi mendapat role `USER`. `USER` adalah warga
sekaligus calon pemilik pesta: kepemilikan ditentukan oleh
`pesta.pemilik_user_id`, bukan oleh role terpisah. Petugas menautkan akun warga
saat membuat pesta lewat kolom **Email akun pemilik**.

Catatan migrasi: role lama `CUSTOMER` dan `PEMILIK_PESTA` otomatis diubah
menjadi `USER` oleh migrasi database, dan aplikasi tetap membacanya sebagai
`USER` selama masa transisi.

## 2. Alur masuk (semua role)

```mermaid
flowchart TD
    A[Buka aplikasi] --> B{Sudah login?}
    B -- Belum --> C[Login]
    C --> C1[Email + password]
    C --> C2[Google Sign-In]
    C1 --> D{Valid?}
    C2 --> D
    D -- Tidak --> C
    D -- Ya --> E[AuthBloc menyimpan user + token]
    E --> F[HomePage sesuai role]
    B -- Sudah --> F
    C --> G[Lupa password]
    G --> G1[Email reset] --> G2[Buka tautan] --> G3[Password baru] --> C
    C --> H[Daftar akun]
    H --> H1[Role default USER] --> H2[Verifikasi email] --> C
```

Profil tersedia untuk semua role: ubah nama/telepon/avatar, ganti email, ganti password, atur notifikasi, dan logout.

## 3. USER (warga / pemilik pesta)

Tujuan: melihat pesta miliknya, memantau transaksi pajaknya, dan mencatat
Petua'. Tidak ada akses membuat pesta/transaksi dalam navigasi.

```mermaid
flowchart TD
    A[Beranda] --> B[Ringkasan hari ini dari transaksi pesta miliknya]
    A --> C[Pesta saya]
    C --> C1[Hanya pesta yang pemilikUserId-nya dia]
    C1 --> C2[Detail pesta: pemilik, NIK, alamat, HP, wilayah, surat izin]
    C2 --> C3[Buat transaksi? tidak ada tombol]
    A --> D[Petua']
    D --> D1[Lihat petua untuk pestanya + petua yang ia catat]
    D --> D2[Tambah petua UANG atau HEWAN]
    D2 --> D3[Simpan] --> D1
    A --> E[Verifikasi struk]
    E --> E1[Scan / masukkan kode struk]
    E1 --> E2[Lihat status, jenis hewan, nominal, nama pesta]
    A --> F[Profil]
```

Catatan implementasi: daftar pesta, transaksi, dan petua sudah difilter ke
kepemilikan akun. Petua yang dicatat sendiri tetap terlihat walaupun pestanya
belum ditautkan.

## 4. PEMUNGUT (petugas lapangan)

Tujuan: mencatat pesta, membuat transaksi, menerima pembayaran, mencetak/membagikan struk, dan melihat laporan.

Navigasi bawah: **Beranda · Transaksi · Pesta · Petua' · Profil**.

### 4.1 Alur harian

```mermaid
flowchart TD
    A[Login] --> B[Beranda]
    B --> B1[Metrik hari ini: lunas, transaksi, menunggu, dibatalkan]
    B --> B2[Aksi cepat: Transaksi, Pesta, Petua, Verifikasi, Laporan]
    B2 --> C{Sudah ada pesta?}
    C -- Belum --> D[Tambah pesta]
    D --> D1[Isi nama pesta, tanggal, pemilik, NIK, alamat, HP, kecamatan, lembang, surat izin]
    D1 --> D2[Simpan] --> E
    C -- Ya --> E[Buka detail pesta]
    E --> F[Buat transaksi untuk pesta ini]
    F --> F1[Pilih jenis hewan: Kerbau / Babi]
    F1 --> F2[Pilih metode: Tunai / Transfer / QRIS / DANA / BRIVA]
    F2 --> F3[Nominal diambil otomatis dari tarif di database]
    F3 --> G{Metode?}
    G -- TUNAI --> H[Transaksi langsung LUNAS]
    H --> H1[StrukPage: struk siap cetak / bagikan]
    G -- NON-TUNAI --> I[Transaksi PENDING]
    I --> I1[PembayaranQrisPage]
```

### 4.2 Alur pembayaran non-tunai (QRISGate)

```mermaid
flowchart TD
    A[PembayaranQrisPage dibuka] --> B[POST /api/payments/qrisgate/transaksi]
    B --> C[Sesi Payment PENDING + QR + total pajak + kode unik]
    C --> D{Warga bayar?}
    D -- Belum --> E[Polling status tiap 5 detik]
    D -- QR kedaluwarsa ±15 menit --> F[Tekan Buat sesi baru]
    F --> B
    E --> G{Status}
    G -- PAID --> H[Transaksi LUNAS]
    H --> I[Tombol lihat struk]
    G -- EXPIRED / CANCELLED --> F
    G -- MISMATCH --> J[Tampilkan perlu dicek, hubungi admin]
    B -. webhook payment.paid .-> H
```

Setelah lunas, Pemungut dapat membuka struk, mencetak, dan mengirim ringkasan ke WhatsApp. Pemungut **tidak** bisa void transaksi atau mengubah tarif.

### 4.3 Laporan

- Buka **Laporan** dari aksi cepat. Ada tiga tab: **Ringkasan**, **Per Acara**,
  dan **Rekap**.
- **Ringkasan**: pilih rentang tanggal; lihat total pajak lunas, jumlah
  lunas/menunggu/void, per jenis hewan, per metode bayar, dan rekonsiliasi
  QRISGate. Data dihitung dari cache lokal.
- **Per Acara**: cari/pilih pesta; lihat total lunas, petugas penerima, dan
  seluruh transaksi (status, metode, waktu bayar). Bisa ekspor PDF/XLSX.
- **Rekap**: pilih bulanan/tahunan dan tahun; lihat matriks Rambu Solo,
  Rambu Tuka, dan Belum ditentukan. Tap periode/kategori untuk drill-down
  daftar acara.
- Rekap memakai tanggal pembayaran dan zona waktu perangkat. Satu acara bisa
  muncul di beberapa periode jika pembayarannya tersebar.
- Per Acara dan Rekap memerlukan koneksi internet.
- Pemungut/admin dapat mengubah kategori pesta lewat detail pesta; perubahan
  dicatat di riwayat.
- Rekonsiliasi hanya menghitung satu pembayaran `PAID` terakhir per transaksi.

## 5. ADMIN

Tujuan: operasional harian + kontrol pembatalan, tarif, dan pengguna.

```mermaid
flowchart TD
    A[Login] --> B[Beranda admin]
    B --> C[Semua alur Pemungut]
    B --> D[Kelola pengguna]
    D --> D1[Lihat daftar akun: email, role, status]
    D1 --> D2[Ubah role lewat menu]
    D2 --> D3[PATCH/PUT /api/admin/users/:id/role] --> D1
    B --> E[Atur tarif]
    E --> E1[Pilih Kerbau / Babi]
    E1 --> E2[Isi nominal baru] --> E3[Simpan]
    B --> F[Buka transaksi]
    F --> F1[Detail struk]
    F1 --> F2{Perlu batalkan?}
    F2 -- Ya --> F3[Isi alasan minimal 5 karakter]
    F3 --> F4[Status VOID + alasan + pelaku + waktu]
    F2 -- Tidak --> F1
```

Kemampuan Admin saat ini:

- Semua kemampuan Pemungut.
- Mengubah tarif pajak.
- Void transaksi (`PENDING` maupun `LUNAS`) dengan alasan wajib.
- Melihat dan mengubah role pengguna.

Admin **tidak** bisa menghapus transaksi; pembatalan hanya lewat VOID.

## 6. SUPER_ADMIN

Di kode saat ini Super Admin memakai UI dan izin yang sama dengan Admin. Alur yang berjalan:

```mermaid
flowchart TD
    A[Login] --> B[Beranda]
    B --> C[Seluruh alur Admin]
    C --> D[Kelola pengguna & role]
    C --> E[Atur tarif]
    C --> F[Void transaksi]
```

Rencana yang belum ada di UI: kelola pegawai/NIP, master kecamatan & lembang, riwayat perubahan tarif, dan pembatasan ubah tarif hanya Super Admin. Saat ini backend mengizinkan `ADMIN` dan `SUPER_ADMIN` mengubah tarif.

## 7. PIMPINAN

Dashboard dan laporan bersifat read-only untuk seluruh wilayah, tanpa membuat transaksi atau mengubah data.

```mermaid
flowchart TD
    A[Login] --> B[Dashboard pimpinan]
    B --> B1[Metrik hari ini: lunas, transaksi, menunggu, dibatalkan]
    B --> B2[Aksi cepat: Verifikasi, Laporan]
    B2 --> C[Laporan read-only]
    C --> C1[Pilih rentang tanggal]
    C1 --> C2[Total pajak, per jenis, per metode]
    C2 --> C3[Rekonsiliasi QRISGate]
    B --> D[Transaksi terbaru]
    D --> D1[Buka struk tanpa tombol bayar/void]
```

Batasan yang sudah diterapkan:

- `GET /api/laporan/ringkasan` mengizinkan role `PIMPINAN` lewat `reportProtect`.
- Dashboard memuat metrik karena `canViewLaporan = isStaff || isPimpinan`.
- Aksi cepat Transaksi/Pesta/Petua/Tarif tidak ditampilkan untuk Pimpinan.
- Tombol "Bayar dengan QRIS" di struk hanya muncul untuk petugas.
- Void dan ubah tarif tetap ditolak backend.

Belum tersedia: export Excel/PDF, filter per kecamatan, dan target vs realisasi.

## 8. OPD

Read-only untuk kecamatan yang ditugaskan. Penugasan disimpan di tabel `user_wilayah` dan diatur Admin lewat ikon peta pada kartu pengguna ber-role OPD (`PUT /api/admin/users/:id/wilayah`).

```mermaid
flowchart TD
    A[Login OPD] --> B[Dashboard wilayah tugas]
    B --> B1[Metrik & transaksi terbaru hanya wilayah tugas]
    B --> C[Pesta di kecamatan tugas]
    C --> D[Buka detail pesta]
    D --> E[Tidak ada tombol buat transaksi]
    B --> F[Laporan read-only]
    F --> G[Hanya transaksi pesta di wilayah tugas]
```

Pembatasan yang diterapkan:

- `GET /api/pesta`, `/transaksi`, `/petua`, dan `/laporan/ringkasan` difilter ke kecamatan tugas.
- Detail pesta/transaksi di luar wilayah dijawab `404`.
- OPD tidak bisa membuat pesta/transaksi/Petua', void, atau ubah tarif.
- OPD tanpa wilayah tidak melihat data apa pun.
- Filter Petua' memakai nama pesta yang boleh dilihat karena Petua' belum punya relasi `pestaId`.

## 9. Penautan USER ke pesta

Warga cukup mendaftar seperti biasa (role `USER`), tanpa perlu diubah role-nya
oleh Admin. Saat petugas membuat pesta, isi **Email akun pemilik** dengan email
akun warga tersebut. Backend menyimpan `pesta.pemilik_user_id` dan akun
langsung dapat melihat pesta itu.

```mermaid
flowchart TD
    A[Warga daftar akun] --> B[Role USER]
    B --> C[Petugas buat pesta]
    C --> D[Isi Email akun pemilik]
    D --> E[Simpan pesta: pemilik_user_id terisi]
    E --> F[Warga login]
    F --> G[Dashboard: transaksi pesta miliknya]
    G --> H[Pesta saya: detail + surat izin]
    H --> I[Tidak ada tombol buat transaksi]
    G --> J[Petua' untuk pestanya]
```

Pembatasan yang diterapkan:

- `GET /api/pesta`, `/transaksi`, dan `/petua` difilter ke pesta dengan `pemilikUserId` miliknya.
- Detail pesta/transaksi milik orang lain dijawab `404`.
- Tidak bisa membuat pesta/transaksi, void, atau ubah tarif.
- `USER` boleh mencatat Petua' (petugas lapangan tetap bisa mencatat atas nama warga).
- Pesta lama yang belum punya `pemilik_user_id` bisa ditautkan lewat detail
  pesta → **Tautkan pemilik pesta** (khusus petugas/admin). Email dikosongkan
  untuk melepas tautan.
- Penautan/pelepasan pemilik memerlukan koneksi internet dan pesta sudah
  tersinkron ke server.

## 10. Publik (tanpa login)

- Verifikasi struk melalui hasil scan QR: `GET /api/public/verifikasi/:kode`.
- Menampilkan kode struk, status, jenis hewan, nominal, metode, tanggal bayar, nama pesta, tanggal acara, nama pemilik, kecamatan/lembang, nomor surat izin.
- Tidak menampilkan NIK, nomor HP, dan alamat.
- Struk berstatus `VOID` dijawab `410` ("sudah dibatalkan").

## 11. Siklus status transaksi

```mermaid
stateDiagram-v2
    [*] --> LUNAS: metode TUNAI
    [*] --> PENDING: metode non-tunai
    PENDING --> LUNAS: webhook payment.paid / polling
    PENDING --> PENDING: sesi QR kedaluwarsa, buat sesi baru
    PENDING --> VOID: dibatalkan Admin (alasan wajib)
    LUNAS --> VOID: dibatalkan Admin (alasan wajib)
    PENDING --> MISMATCH: total webhook tidak sama
    MISMATCH --> LUNAS: dicek manual (belum ada UI khusus)
```

Aturan penting:

- Nominal pajak resmi selalu `transaksi.nominal`; kode unik QRISGate hanya bagian dari total transfer.
- Satu transaksi boleh punya banyak sesi pembayaran; sesi lama otomatis tidak berlaku.
- Transaksi `VOID` tidak dilunasi otomatis oleh webhook.
- Pembayaran yang tetap masuk setelah VOID harus diselesaikan manual/refund.

## 12. Catatan operasional webhook

Jika log menampilkan `[webhook] signature ditolak: stale-timestamp`, jam server berbeda lebih dari 5 menit dari waktu QRISGate. Perbaiki sinkronisasi waktu server (NTP), bukan mengubah kode:

```bash
timedatectl status
sudo timedatectl set-ntp true
```

Setelah jam benar, kirim ulang event dari dashboard QRISGate. Signature memakai `HMAC_SHA256(timestamp + "." + rawBody)` dengan toleransi 300 detik.

## 13. Kesenjangan utama terhadap spesifikasi RBAC

| Kesenjangan | Dampak |
|---|---|
| Pimpinan sudah read-only, OPD & Pemilik sudah difilter | Sisa risiko ada pada kualitas data penugasan |
| Filter Petua' OPD/Pemilik memakai nama pesta | Nama pesta kembar bisa membuat data tidak akurat |
| Pesta lama belum punya `pemilik_user_id` | Pemilik tidak melihat pesta lama sampai ditautkan ulang |
| Semua role non-staf sudah dibatasi ke data miliknya/wilayahnya | Kebocoran NIK/alamat antar akun warga sudah ditutup |
| Belum ada UI penautan pemilik untuk pesta lama | Harus lewat form baru atau database |
| Ubah tarif masih bisa dilakukan Admin | Spesifikasi menyebut hanya Super Admin |
| Belum ada UI verifikasi manual pembayaran non-tunai | `MISMATCH` hanya bisa ditangani lewat database |
| Laporan detail/rekap butuh internet | Ringkasan lama tetap jalan dari cache lokal |
