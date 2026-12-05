# Spesifikasi Aplikasi Pajak Potong Hewan — LJI Toraja

Dokumen ini merangkum hasil wawancara dengan Pak Kalfin (Dir. LJI) dan keputusan desain yang sudah dipilih. Dipakai sebagai acuan sebelum implementasi; bagian **Risiko & Keputusan Terbuka** harus diselesaikan dulu.

## 1. Ringkasan Produk

Aplikasi internal untuk **petugas pemungut pajak potong hewan**. Petugas mencatat dan memproses pembayaran di lokasi pesta, mencetak struk ber-QR, dan seluruh transaksi masuk ke admin. Bukan aplikasi untuk masyarakat umum.

- Jenis hewan: **Kerbau** dan **Babi**.
- Metode pembayaran: **Tunai, Transfer, QRIS, DANA, Briva**.
- Setiap transaksi menghasilkan **struk ber-QR** yang bisa dicetak ulang dan dikirim ke WhatsApp.
- Ada modul **Petua'** (catatan sumbangan adat) yang diisi pemilik pesta.
- 6 role: Super Admin, Admin, Pimpinan, OPD Terkait, Pemungut Pajak, Pemilik Pesta.

## 2. Keputusan yang Sudah Dikunci

| # | Topik | Keputusan |
|---|---|---|
| 1 | Alur dana | **Hybrid**: tunai dicatat manual (langsung lunas), non-tunai lewat **QRISGate** berstatus menunggu konfirmasi |
| 2 | Kondisi offline | Input tetap jalan; **struk dicetak lokal dengan tanda "BELUM TERVERIFIKASI"**, QR aktif setelah sinkron |
| 3 | Akses Pemilik Pesta | Punya akun, verifikasi **OTP via email** (lihat risiko R2) |
| 4 | Dasar nilai pajak | **Tarif tetap per jenis hewan** (Kerbau/Babi), bukan persentase |
| 5 | Granularitas struk | **Satu struk per hewan** (3 hewan = 3 struk) |
| 6 | Pembatalan | **Admin & Super Admin** boleh void, wajib alasan + audit log; nomor struk hangus |
| 7 | Kirim struk ke WA | **Share sheet `wa.me`**, boleh dari petugas maupun Admin |
| 8 | Isi QR | URL verifikasi publik **tanpa nomor HP dan alamat** pemilik |
| 9 | Akun petugas | **Satu akun per petugas**, histori terikat ke individu |
| 10 | Schema lama | **Bongkar total**; `Order` (sisa template) dihapus, role String diganti enum 6 role |
| 11 | Status pembayaran | Tunai = lunas; **pending hanya untuk non-tunai**, kedaluwarsa **1x24 jam** |
| 12 | Ubah tarif | **Super Admin**, dengan riwayat siapa/kapan/nilai lama; struk lama memakai tarif saat transaksi |
| 13 | Master wilayah | Kecamatan & Lembang/Kelurahan **dikelola di aplikasi** oleh Super Admin |
| 14 | Relasi Petua' | **Opsional tertaut** ke pesta/transaksi |
| 15 | Cetak ulang | **Nomor sama + label "SALINAN"** + counter cetak + log |
| 16 | Volume | 50–200 transaksi/hari (asumsi puncak musim pesta) |
| 17 | Scope OPD | OPD bisa ditugaskan ke **beberapa kecamatan**, read-only |
| 18 | Payment gateway | **QRISGate** (QRIS dinamis + kode unik, webhook HMAC, dana langsung ke rekening merchant, biaya flat Rp 100/transaksi dari saldo kredit) |
| 19 | Cetak struk | **Bluetooth thermal** untuk petugas + **PDF** sebagai cadangan |
| 20 | NIK pemilik | **Wajib** dicatat |
| 21 | Foto Petua' | **Tanpa batas jumlah** per catatan (perlu batas ukuran file) |
| 22 | Akses Pemilik Pesta | Boleh melihat **semua transaksi dalam pestanya**, plus Petua' miliknya |
| 23 | Laporan | Rekap harian per kecamatan, per jenis hewan, per metode bayar, realisasi vs target, export Excel & PDF, rekonsiliasi setoran bank |

## 3. Matriks RBAC

`✓` penuh · `W` hanya wilayah yang ditugaskan · `O` hanya data miliknya · `R` baca saja · `–` tidak ada

| Kemampuan | Super Admin | Admin | Pimpinan | OPD | Pemungut | Pemilik Pesta |
|---|---|---|---|---|---|---|
| Kelola pegawai & role | ✓ | – | – | – | – | – |
| Kelola tarif pajak | ✓ | – | – | – | – | – |
| Kelola master wilayah | ✓ | – | – | – | – | – |
| Buat/ubah data pesta & surat izin | ✓ | ✓ | – | – | ✓ | – |
| Buat transaksi | ✓ | ✓ | – | – | ✓ | – |
| Verifikasi pembayaran non-tunai | ✓ | ✓ | – | – | – | – |
| Void transaksi | ✓ | ✓ | – | – | – | – |
| Cetak ulang struk | ✓ | ✓ | – | – | O | – |
| Kirim struk ke WA | ✓ | ✓ | – | – | O | – |
| Lihat transaksi | ✓ | ✓ | R | RW | O | O |
| Isi Petua' | ✓ | ✓ | – | – | ✓ | O |
| Lihat Petua' & foto | ✓ | ✓ | R | RW | O | O |
| Dashboard & laporan | ✓ | ✓ | ✓ | W | O | – |
| Export laporan | ✓ | ✓ | ✓ | W | – | – |

Catatan: Pemilik Pesta hanya bisa melihat transaksi & petua' miliknya sendiri, dan hanya setelah akun terverifikasi OTP.

## 4. ERD (rencana Prisma)

```
User            1─1 Pegawai          1─N PegawaiWilayah ─N─1 Kecamatan
  │ role: SUPER_ADMIN | ADMIN | PIMPINAN | OPD | PEMUNGUT | PEMILIK_PESTA
  │
  ├─1 PemilikPesta
  │
  └─1─N Transaksi (petugas)
        │
        ├─N─1 Pesta ─N─1 Kecamatan ─1─N Lembang
        ├─1─1 Hewan
        ├─N─1 TarifPajak (snapshot nominal)
        └─1─N StrukLog

Petua            N─1 Pesta (opsional)
  └─1─N PetuaFoto
```

### Model & field inti

- **User** — `id, email, passwordHash, phone, role(enum), isVerified, otpCodeHash, otpExpiresAt, status, createdAt`
- **Pegawai** — `id, userId(unique), nip, jabatan, opd, status`; `PegawaiWilayah(pegawaiId, kecamatanId)`
- **PemilikPesta** — `id, userId(unique), nama, nik?, alamat, noHp`
- **Kecamatan** — `id, kode, nama`; **Lembang** — `id, kecamatanId, kode, nama, jenis(KELURAHAN|LEMBANG)`
- **Pesta** — `id, namaPesta, tanggalAcara, pemilikId, alamat, noHp, kecamatanId, lembangId, noSuratIzin(unique), ditujukanUntuk, catatan, status`
- **Hewan** — `id, pestaId, jenis(KERBAU|BABI), nilaiHewan?, catatan`
- **TarifPajak** — `id, jenisHewan, nominal, berlakuMulai, berlakuSampai?, createdBy, createdAt`; **TarifLog** mencatat nilai lama/baru
- **Transaksi** — `id, kodeStruk(unique), pestaId, hewanId(unique), petugasId, tarifId, jenisHewan, nominal, metode(TUNAI|TRANSFER|QRIS|DANA|BRIVA), status(PENDING|LUNAS|VOID), gatewayRef?, buktiBayarUrl?, dibayarAt?, verifiedBy?, voidBy?, voidReason?, voidAt?, deviceId, createdAt, syncedAt`
- **StrukLog** — `id, transaksiId, aksi(PRINT|REPRINT|KIRIM_WA), salinanKe, olehUserId, createdAt`
- **Petua** — `id, pestaId?, namaPesta, tanggalAcara, jenis(UANG|HEWAN), nominal?, jenisHewan?, jumlahHewan?, namaPemberi, ditujukanKepada, catatan, createdByUserId, createdAt`
- **PetuaFoto** — `id, petuaId, url, urutan`
- **VerificationToken** — untuk halaman verifikasi QR publik (`kodeStruk`, `token`, `expiresAt?`)

Semua nominal `Decimal(12,2)`; semua transaksi keuangan **tidak boleh dihapus** (void saja).

## 5. Alur Status Transaksi

```
Tunai:            [dibuat] ──► LUNAS ──► struk bisa dicetak
Non-tunai:        [dibuat] ──► PENDING ──(callback gateway / verifikasi admin)──► LUNAS
PENDING kadaluarsa (batas waktu?) ──► VOID
LUNAS ──(Admin/Super Admin, alasan wajib)──► VOID  (nomor struk hangus, tidak dipakai ulang)
```

- Struk hanya terbit saat status **LUNAS**.
- Transaksi offline tersimpan lokal dengan `syncedAt = null`; struk baru bisa dicetak setelah sinkron dan nomor struk dikonfirmasi server.

## 6. Struk, QR, dan Penomoran

**Nomor struk (aman untuk offline):**
`{KODE_OPD}-{KODE_KEC}-{YYMM}-{URUT_DEVICE}` → contoh `LJI-TU-2612-0007`

- Urutan dibuat **di device** (disimpan lokal, reset per bulan), sehingga tidak bentrok saat offline.
- Server tetap punya unique constraint; jika terjadi tabrakan saat sync, transaksi ditandai konflik untuk diperbaiki Admin (tidak otomatis diganti agar nomor di struk tetap valid).

**Isi struk:**
- Header instansi (LJI / Pemerintah Kabupaten), judul "STRUK PEMBAYARAN PAJAK POTONG HEWAN"
- Nomor struk, tanggal & jam, status **LUNAS**
- Nama pesta, tanggal acara, nama pemilik, alamat, HP/WA, kelurahan/lembang, kecamatan
- No surat izin, "Ditujukan untuk", jenis hewan, tarif, nominal, metode pembayaran
- Nama + NIP petugas pemungut
- QR verifikasi
- Footer: dasar hukum/Perda, catatan bahwa struk sah tanpa tanda tangan basah (perlu konfirmasi)
- Saat cetak ulang: label **SALINAN ke-N** dan timestamp cetak

**QR:** berisi `https://<domain>/v/{kodeStruk}?t={token}` (token acak 32 byte, bukan data PII mentah). Halaman verifikasi menampilkan nomor struk, tanggal, jenis hewan, nominal, status, dan **nama pemilik** — tanpa nomor HP dan alamat. Struk kertas tetap memuat HP/alamat karena hanya dipegang pemilik.

**Kirim WA:** buka `wa.me/<noHp>?text=<ringkasan + link struk/verifikasi>` dari HP petugas; status kirim dicatat manual di `StrukLog` (tidak ada bukti terkirim dari WhatsApp).

## 7. Rencana Endpoint

**Publik**
- `GET /api/public/transaksi/:kodeStruk?t=` — halaman verifikasi QR
- `POST /api/auth/register-pemilik`, `POST /api/auth/otp/request`, `POST /api/auth/otp/verify`

**Auth & profil**
- `POST /api/auth/login`, `POST /api/auth/logout`, `POST /api/auth/forgot-password`, `POST /api/auth/reset-password`
- `GET/PUT /api/users/profile`, `PUT /api/users/password`

**Operasional (Pemungut/Admin)**
- `GET/POST /api/pesta`, `GET/PUT /api/pesta/:id`
- `POST /api/transaksi`, `GET /api/transaksi`, `GET /api/transaksi/:id`
- `POST /api/transaksi/:id/verify` (non-tunai → lunas)
- `POST /api/transaksi/:id/void` (Admin/Super Admin, alasan wajib)
- `POST /api/transaksi/:id/reprint` (mencatat SALINAN ke-N)
- `POST /api/transaksi/sync` (batch dari device offline)
- `GET/POST /api/petua`, `GET/PUT /api/petua/:id`

**Admin & pimpinan**
- `GET/POST/PUT /api/admin/pegawai`, `GET/PUT /api/admin/users/:id/role`
- `GET/POST/PUT /api/admin/tarif`
- `GET/POST/PUT /api/admin/wilayah`
- `GET /api/admin/laporan?dari=&sampai=&kecamatan=&jenis=`, `GET /api/admin/laporan/export`
- `GET /api/admin/dashboard`

**Integrasi**
- `POST /api/payments/callback` (gateway non-tunai)

## 8. Risiko & Keputusan Terbuka

**R1 — Selesai.** QR tidak lagi menampilkan HP/alamat. Token acak + `noindex` + rate limit tetap wajib.

**R2 — OTP lewat email (masih terbuka).** Banyak pemilik pesta di Toraja kemungkinan tidak punya email aktif, sehingga akun tidak bisa diverifikasi sendiri. Perlu fallback: petugas membuatkan akun & memverifikasi identitas di lokasi, atau menambah OTP SMS/WA.

**R3 — Selesai.** Struk dicetak lokal saat offline dengan tanda "BELUM TERVERIFIKASI"; QR baru aktif setelah sinkron.

**R4 — Kode unik QRISGate mengubah nominal.** QRISGate menambahkan kode unik Rp 1–10 (maksimal Rp 20) ke nominal, sehingga yang ditransfer warga = **pajak + kode unik**. Struk pajak harus tetap menampilkan nominal pajak resmi, sementara bukti pembayaran menampilkan total termasuk kode unik. Ini harus tercermin di laporan dan rekonsiliasi, agar selisih Rp 1–20 tidak dianggap kelebihan bayar.

**R5 — Instruksi QRISGate kedaluwarsa ±15 menit.** Keputusan pending 1x24 jam tidak berlaku di sisi gateway: setelah 15 menit QR/instruksi mati dan transaksi harus dibuat ulang. Perlu aturan: satu transaksi pajak boleh punya beberapa percobaan pembayaran, dan status akhir mengikuti percobaan yang lunas.

**R6 — Merchant & settlement.** Dana masuk langsung ke rekening bank merchant QRISGate, bukan ke sistem. Perlu dipastikan rekening OPD/bendahara yang dipakai, siapa memegang akun QRISGate, dan siapa mengisi saldo kredit (biaya Rp 100/transaksi). Merchant GoPay hanya mendukung QRIS statis sehingga pembeli harus mengetik nominal sendiri — risiko salah ketik.

**Keputusan terbuka lainnya:**
- Webhook butuh URL publik HTTPS; untuk pengujian lokal perlu tunnel (mis. cloudflared/ngrok).
- Refund/kelebihan bayar dan alur pembatalan setelah pembayaran masuk.
- Model printer 58mm / 80mm / POS — desain struk dibuat adaptif sampai diputuskan.
- Retensi & ukuran maksimal file foto Petua'.
- Dasar hukum yang dicetak di struk dan apakah perlu verifikator/tanda tangan digital.
- Kebijakan retensi data pribadi dan backup.

## 9. Integrasi QRISGate (sudah diimplementasikan)

Endpoint yang tersedia di backend:

| Method | Path | Keterangan |
|---|---|---|
| `POST` | `/api/payments/qrisgate/transaksi` | Buat sesi pembayaran untuk `Transaksi`; nominal diambil dari `transaksi.nominal` di database |
| `GET` | `/api/payments/qrisgate/:externalOrderId` | Status lokal + fallback polling ke gateway; melunasi `Transaksi` bila sudah dibayar |
| `POST` | `/api/payments/qrisgate/checkout` | Jalur lama untuk model `Order` (dipertahankan) |
| `POST` | `/api/webhooks/qrisgate` | Webhook publik, signature HMAC, anti-replay 5 menit, idempoten per `X-QRISGate-Delivery-Id` |

- Signature diverifikasi sebagai `HMAC_SHA256(timestamp + "." + rawBody)` di atas **byte mentah** (router dipasang sebelum `express.json()`).
- Status webhook: `payment.paid` → `PAID` + `Transaksi.status = LUNAS` (+ `paidAt`); `payment.expired` → `EXPIRED`; `payment.cancelled` → `CANCELLED`. Total yang tidak cocok ditandai `MISMATCH`, bukan langsung dilunasi. Transaksi `VOID` tidak ikut dilunasi otomatis.
- Satu `Transaksi` boleh punya banyak `Payment` (satu QRISGate `externalOrderId` per percobaan); `Transaksi.gatewayRef` menyimpan percobaan terakhir. Nominal resmi pajak tetap `transaksi.nominal`; kode unik hanya ada di total pembayaran.
- Flutter: halaman `PembayaranQrisPage` menampilkan QR dinamis, hitung mundur, dan polling 5 detik sampai `PAID`/kedaluwarsa.
- Rekonsiliasi: `/api/laporan/ringkasan` mengembalikan `rekonsiliasi` (`totalPajakGateway`, `totalKodeUnik`, `totalDiterimaGateway`, `selisih`, `kelebihanBayar`). Hanya satu `Payment` PAID terakhir per transaksi yang dihitung; kode unik dipisahkan dari pajak sehingga selisih Rp 1–20 tidak dianggap kelebihan bayar.
- Environment: `QRISGATE_BASE_URL`, `QRISGATE_API_KEY`, `QRISGATE_WEBHOOK_SECRET`, `QRISGATE_RETURN_URL`.
- Unit test signature: `npm test` (7 kasus).
- Kolom `referenceType`/`referenceId` pada `payments` membedakan `TRANSACTION` dan `ORDER`; helper `lib/paymentSync.js` yang melunasi referensinya.
- Belum bisa diuji live: `QRISGATE_API_KEY` dan `QRISGATE_WEBHOOK_SECRET` masih kosong. Jalankan `npx prisma migrate deploy` agar kolom `transaksi.gateway_ref` tersedia.
