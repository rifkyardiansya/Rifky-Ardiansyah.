# 🍽️ Restoran Nusantara — Dokumentasi Lengkap

> 📖 Berkas ini adalah dokumentasi lengkap. Untuk ringkasan cepat, lihat [README utama](../README.md).

Prototype aplikasi web restoran yang mengimplementasikan **5 modul** dari dokumen blueprint:
pemesanan scan barcode, kasir POS, reservasi meja, manajemen stok, dan laporan keuangan standar akuntansi.

Dirancang agar **dapat langsung dijalankan & didemokan di laptop** tanpa Docker, database server, atau
payment gateway sungguhan.

---

## 🚀 Cara Menjalankan

```bash
npm install          # pasang dependency
npm run db:seed      # buat & isi database (SQLite) dengan data demo
npm run dev          # jalankan server → http://localhost:3000
```

> Database otomatis di-seed saat aplikasi pertama kali diakses, jadi `db:seed` opsional.

### Akun Demo

| Username | Password | Role | Kemampuan |
|---|---|---|---|
| `admin` | `admin123` | Administrator | Akses penuh + panel admin |
| `manager` | `manager123` | Manager | Stok, PO, void, seluruh laporan keuangan |
| `kasir` | `kasir123` | Kasir | POS, shift kasir, Z-Report, check-in tamu |
| `customer` | `customer123` | Customer | Scan barcode, pesan, buat reservasi |

Halaman **Customer Portal**, **Kitchen Display**, dan **Beranda** dapat diakses tanpa login.

---

## 📚 Peta Modul

| Modul | Halaman | Rute | Fitur Utama |
|---|---|---|---|
| **1. Customer Portal** | `/customer` | Scan barcode (kamera ZXing + input manual), katalog menu, keranjang, catatan item, 4 metode bayar, struk digital, riwayat & tracking pesanan |
| **2. POS / Kasir** | `/pos` | Opening/closing shift, katalog touch, void transaksi, Z-Report, cetak struk 80mm, kontrol ketersediaan menu |
| **2. Kitchen Display** | `/kitchen` | 3 kolom status (masuk → masak → siap), timer pesanan, berubah otomatis antar tab |
| **3. Reservasi** | `/booking` | Cek ketersediaan slot, denah ruangan, 4 paket, deposit 25%, QR e-ticket, check-in, pembatalan + refund |
| **4. Stok & Bahan Baku** | `/inventory` | Alert stok menipis & kedaluwarsa, Purchase Order, penerimaan GRN (moving average), stock opname, resep & HPP |
| **5. Laporan Keuangan** | `/reports` | Dashboard chart, Laba Rugi, Neraca Saldo, Arus Kas, penjualan per produk/kasir/metode, Buku Besar, Laporan PPN, ekspor CSV |
| **Payment Gateway** | `/pay/[token]` | Halaman QRIS / Kartu / VA (simulasi Midtrans–Xendit), signature HMAC-SHA512, webhook idempotent, struk PDF 80mm |
| **Notifikasi** | `/notifications` | Outbox email/SMS/WhatsApp, monitor transaksi gateway, log webhook, event realtime |
| **Admin** | `/admin` | Manajemen akun, matriks RBAC, status keamanan, riwayat ekspor laporan, aktivitas jurnal, **panel antrean job** |
| **PWA & Offline** | `/offline` | Install ke home screen, keranjang tersimpan di IndexedDB, antrean pesanan offline, push notification |
| **Worker** | — (proses terpisah) | Antrean job Redis + penjadwal: laporan harian otomatis 23:00 WIB, retry outbox notifikasi |

---

## 🏗️ Arsitektur

```
┌──────────────────────────────────────────────────────────────┐
│  PRESENTATION  — Next.js 14 App Router + Tailwind CSS (PWA)   │
│   /customer  /pos  /kitchen  /booking  /inventory  /reports │
├──────────────────────────────────────────────────────────────┤
│  APPLICATION  — Route Handlers + Zod validation + RBAC guard │
│                  src/app/api/v1/**                           │
├──────────────────────────────────────────────────────────────┤
│  DOMAIN       — order · booking · inventory · report service │
│                  (tidak tahu-menahu HTTP maupun SQL)          │
├──────────────────────────────────────────────────────────────┤
│  INFRASTRUCTURE — better-sqlite3 · repository · auth (JWT)   │
└──────────────────────────────────────────────────────────────┘
```

### Struktur Direktori

```
src/
├── app/                      # Halaman (App Router) + REST API Route Handlers
│   ├── api/v1/               # API sesuai blueprint §5
│   ├── customer|pos|kitchen|booking|inventory|reports|admin/
│   └── login/
├── components/               # AppShell, UI kit, Receipt, FloorMap, BarcodeScanner
├── lib/                      # store (state), api client, analytics, utils
├── server/                   # Backend (tidak pernah masuk bundle browser)
│   ├── auth/                 # scrypt password hashing + JWT (jose)
│   ├── db/                   # schema.sql, client, seed
│   ├── http/                 # ApiError, handler, requireUser
│   └── services/             # logika domain per modul
├── types/                    # TypeScript types
└── middleware.ts             # proteksi route berbasis role
```

---

## 🔗 Integrasi Antar Modul

| Dari | Ke | Yang Terjadi Otomatis |
|---|---|---|
| POS / Customer Order | **Stok** | Setiap penjualan memotong bahan baku sesuai resep (BOM) |
| POS / Customer Order | **Akuntansi** | 6 baris jurnal double-entry: Kas, Pendapatan, Service Charge, PPN, HPP, Persediaan |
| Reservasi | **Akuntansi** | Deposit → Kas (Dr) & Liabilitas Deposit (Cr) |
| Pembatalan reservasi | **Akuntansi** | Liabilitas dilepas, penalti diakui sebagai pendapatan |
| Stock Opname | **Akuntansi** | Dr Beban / Cr Persediaan (susut) atau Dr Persediaan / Cr Kas (koreksi) |
| Pembatalan transaksi | **Akuntansi** | Dr Beban Operasional / Cr Kas |
| Reservasi | **Meja** | Meja → `reserved`, lalu `occupied` saat check-in |
| Order lunas | **Stok** | Stok bahan dipotong **hanya saat order lunas**, bersamaan dengan pencatatan HPP |
| Payment Gateway | **Order / Booking** | Webhook terverifikasi -> lunas otomatis + jurnal + notifikasi |
| Setiap service | **Realtime** | Event dikirim ke KDS/customer via SSE tanpa polling |
| Semua laporan | **Jurnal** | Seluruh laporan dihitung ulang dari `ledger_entries` (satu sumber kebenaran) |

### Contoh Jurnal per Transaksi (Ayam Bakar ×2 + Es Teh ×2, Rp 97.020)

| Akun | Debit | Kredit |
|---|---:|---:|
| 1-100 Kas & Bank | 97.020 | — |
| 4-100 Pendapatan Penjualan | — | 84.000 |
| 4-100 Service Charge | — | 4.200 |
| 2-100 Utang PPN | — | 8.820 |
| 5-100 HPP | 27.300 | — |
| 1-200 Persediaan | — | 27.300 |

---

## 🔐 Keamanan

- **Password**: di-hash dengan `scrypt` (salt acak 16 byte, perbandingan *timing-safe*)
- **Sesi**: JWT HS256 di dalam cookie `HttpOnly` + `SameSite=Lax`, berlaku 2 jam
- **RBAC**: 4 role (`customer` < `cashier` < `manager` < `admin`) dijaga di dua lapis —
  `middleware.ts` untuk halaman, dan `requireUser()` untuk setiap endpoint sensitif
- **Validasi input**: seluruh request divalidasi dengan **Zod** sebelum menyentuh database
- **Rate limiting**: login dibatasi 5× gagal / 5 menit / IP (counter direset setelah login berhasil),
  POS 30 req/menit, webhook 120 req/menit. **Redis** bila `REDIS_URL` disetel (sliding window via
  sorted set, berlaku lintas instance), tanpa Redis otomatis memakai window in-memory.
  Lapisan kedua ada di Nginx (`limit_req_zone`)
- **Security headers**: CSP, HSTS, X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy
- **SQL Injection**: seluruh query memakai *prepared statement* berparameter
- **Webhook payment**: signature HMAC-SHA512 diverifikasi (timing-safe), callback bersifat idempotent,
  dan request bersignature salah dicatat sebagai audit tetapi tidak dapat memblokir pembayaran sah
- **Audit trail**: login, penyesuaian stok, pembuatan pembayaran, dan ekspor laporan tercatat di tabel `audit_logs`

---

## 🗄️ Skema Database

**20 tabel**, `src/server/db/schema.sql`:

| Kelompok | Tabel |
|---|---|
| Auth & RBAC | `users` |
| Master data | `categories`, `menu_items`, `menu_recipes`, `restaurant_tables`, `suppliers`, `raw_materials`, `stock_items` |
| Transaksi | `customers`, `orders`, `order_items`, `payments` |
| Kasir | `pos_sessions` |
| Reservasi | `bookings`, `booking_payments`, `payment_configs` |
| Inventory | `purchase_orders`, `purchase_order_items`, `grn`, `stock_adjustments`, `stock_movements` |
| Akuntansi | `accounts`, `ledger_entries`, `financial_reports`, `tax_reports` |
| Audit | `audit_logs` |
| Payment Gateway (Phase 2) | `payment_webhooks` |
| Notifikasi (Phase 2) | `notifications`, `notification_templates` |

### Derbyang / Alur Data

```
Meja QR (NT-MEJA01)  ──scan──▶  Customer Portal  ──▶  orders + order_items
                                                       │
                          ┌────────────────────────────┼────────────────────┐
                          ▼                            ▼                    ▼
                   menu_recipes (BOM)          ledger_entries         stock_items
                   → potong stok               (double entry)        + stock_movements
```

---

## 🔌 Daftar API (mengikuti blueprint §5)

### Auth
| Method | Endpoint | Auth |
|---|---|---|
| POST | `/api/v1/auth/login` | publik |
| GET | `/api/v1/auth/login` (health/seed, tanpa data sensitif) | publik |
| POST | `/api/v1/auth/register` | publik |
| GET/DELETE | `/api/v1/auth/me` | publik |

### Customer
| Method | Endpoint | Auth |
|---|---|---|
| POST | `/api/v1/customer/scan-barcode` | publik |
| GET | `/api/v1/customer/menu` | publik |
| GET | `/api/v1/menu/categories` | publik |
| GET | `/api/v1/menu/items` | publik |
| GET | `/api/v1/customer` (profil & poin) | customer |
| POST | `/api/v1/customer/orders` | publik |

### POS
| Method | Endpoint | Auth |
|---|---|---|
| GET/POST/PATCH | `/api/v1/pos/session` (shift, catatan, tekan antrean) | kasir |
| GET/POST | `/api/v1/pos/transactions` | kasir |
| GET/POST | `/api/v1/pos/transactions/:id/pay` | kasir |
| POST | `/api/v1/pos/transactions/:id/void` | manager |
| GET | `/api/v1/pos/receipt/:id` | kasir |
| GET | `/api/v1/pos/receipt/:id/pdf` (struk 80mm) | kasir |

### Order & Dapur
| Method | Endpoint | Auth |
|---|---|---|
| GET/PATCH | `/api/v1/orders` (filter status/tanggal) | kasir |
| GET/PATCH | `/api/v1/orders/:id` | kasir |

### Payment & Notifikasi
| Method | Endpoint | Auth |
|---|---|---|
| GET/POST | `/api/v1/payment` | kasir / customer |
| GET | `/api/v1/payment/:token` | publik |
| POST/GET | `/api/v1/webhooks/payment-gateway` (HMAC-SHA512) | signature gateway |
| POST | `/api/v1/webhooks/payment-gateway/sign` (utilitas tanda tangan) | admin |
| GET/POST | `/api/v1/notifications` (outbox, statistik) | manager |

### Booking
| Method | Endpoint | Auth |
|---|---|---|
| GET | `/api/v1/booking/availability` | publik |
| GET/POST | `/api/v1/booking` | publik |
| GET/PATCH | `/api/v1/booking/:code` (termasuk check-in) | publik / kasir |
| POST/PATCH | `/api/v1/booking/:code/payment` (deposit, refund) | publik / manager |

### Inventory
| Method | Endpoint | Auth |
|---|---|---|
| GET | `/api/v1/inventory` | publik |
| POST | `/api/v1/inventory/purchase-orders` | manager |
| POST | `/api/v1/inventory/purchase-orders/:id/receive` (GRN, moving average) | manager |
| POST | `/api/v1/inventory/stock-adjustments` | manager |
| PATCH | `/api/v1/inventory/products/:id` (ketersediaan menu) | manager |

### Reports, Snapshot & Operasional
| Method | Endpoint | Auth |
|---|---|---|
| GET | `/api/v1/reports?type=pnl\|balance-sheet\|cash-flow\|sales\|tax\|ledger\|valuation\|trial-balance` | manager |
| GET/POST | `/api/v1/reports/export` (CSV + riwayat laporan harian) | manager |
| GET | `/api/v1/snapshot` (posisi keuangan ringkas untuk dashboard) | manager |
| GET | `/api/v1/audit-logs` (filter `?action=`, statistik) | admin |
| POST | `/api/v1/cron/daily-report` (`Bearer CRON_SECRET` atau sesi manager) | cron |
| GET | `/api/v1/cron/daily-report?preview=1` | publik |
| GET | `/api/v1/events` (SSE: order, payment, booking, kitchen) | publik |
| GET | `/api/health` (DB, keseimbangan jurnal, SSE, memori, uptime) | publik |

> Total 37 endpoint di `/api/v1` + `/api/health` = 38 route.

---

## 🐳 DevOps & Deployment

### Menjalankan dengan Docker

```bash
docker compose up --build          # aplikasi + worker + PostgreSQL + Redis + MinIO
docker compose logs -f app         # log aplikasi
docker compose down -v             # berhenti & hapus volume
```

### Image produksi

```bash
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d
```

Perbedaan produksi: aplikasi tidak publish port langsung (di mediating Nginx untuk TLS),
dibatasi CPU/memory, dan seluruh secret (`JWT_SECRET`, `PAYMENT_GATEWAY_SECRET`, `CRON_SECRET`)
wajib diisi dari environment — compose menolak start bila kosong.

| Berkas | Isi |
|---|---|
| `Dockerfile` | Build 3 tahap: `deps` → `builder` → `runner` (non-root, healthcheck, standalone output) |
| `docker-compose.yml` | Stack pengembangan: app + **worker** + PostgreSQL 16 + Redis 7 + MinIO |
| `docker-compose.prod.yml` | Override produksi: Nginx TLS + limit resource + secret wajib |
| `docker/nginx.conf` | TLS termination, gzip, cache statis, rate limit (auth 5r/m, API 30r/s), passthrough SSE |
| `.dockerignore` | Mengecilkan build context (node_modules, .next, data, tests) |
| `.github/workflows/ci.yml` | typecheck → test → build → smoke test → Docker build → Trivy scan |
| `.github/workflows/cd.yml` | Deploy ke VPS via SSH + health check + verifikasi |

### Health check

```bash
curl http://localhost:3000/api/health
```

Endpoint ini mengembalikan status database, **mengecek keseimbangan jurnal akuntansi**,
jumlah subscriber realtime, penggunaan memori, dan uptime. Docker, Nginx, dan platform
monitoring semuanya membaca endpoint yang sama.

### PWA & Mode Offline

| Fitur | Implementasi |
|---|---|
| Install ke home screen | Event `beforeinstallprompt` + manifest + service worker |
| Keranjang offline | IndexedDB via Dexie (`src/lib/offlineCart.ts`) |
| Antrean pesanan offline | Tabel `pendingOrders`, dikirim otomatis saat koneksi kembali |
| Push notification | Web Push API + handler `push` di service worker |
| Halaman offline | `/offline` sebagai fallback navigasi |

---

## 🧱 Infrastruktur: Redis & Antrean Job (Phase 6)

Dua hal yang biasanya butuh layanan terpisah, sekarang punya **satu antarmuka
dengan fallback otomatis** — aplikasi tetap jalan di laptop tanpa Redis.

| Komponen | File | Tanpa `REDIS_URL` | Dengan `REDIS_URL` |
|---|---|---|---|
| Rate limiter | `src/server/infra/kv.ts` | `Map` per proses | sliding window sorted set + TTL |
| Antrean job | `src/server/queue/queue.ts` | dieksekusi inline | list Redis (reliable queue) |
| Penjadwal | `src/server/queue/scheduler.ts` | tidak aktif | schedule tersimpan di Redis |

### Klien Redis tanpa dependency

`src/server/infra/redis.ts` mengimplementasikan protokol RESP2 di atas `node:net`
— tanpa ioredis, supaya demo tidak perlu Docker. Fiturnya: lazy connect,
reconnect exponential backoff, `AUTH`/`SELECT`, timeout per perintah, dan
backpressure aman (satu koneksi = satu urutan balasan FIFO).

### Antrean job

Pola *reliable queue* klasik: job di-`LPUSH` ke `pending`, worker memindahkannya
dengan `BRPOPLPUSH` ke `active`, lalu menghapusnya dengan `LREM` setelah selesai.
Kalau worker mati di tengah jalan, job masih ada di `active` — tidak hilang.

Job bawaan:

| Job | Schedule | Fungsi |
|---|---|---|
| `daily-report` | setiap hari 23:00 WIB | laporan penjualan + notifikasi ke manager |
| `notification-retry` | tiap 5 menit | kirim ulang notifikasi yang menggantung di status `queued` |

### Menjalankan worker

```bash
# tanpa Redis — keluar dengan pesan informatif, pekerjaan tetap inline di web
npm run worker

# dengan Redis — worker penuh (antrean + penjadwal + heartbeat)
REDIS_URL=redis://127.0.0.1:6379 npm run worker
```

Belum punya Redis? Jalankan Redis palsu (server RESP in-process) untuk mencoba
jalur produksi tanpa Docker:

```bash
npm run redis:fake                                  # terminal 1 → redis://127.0.0.1:6399
REDIS_URL=redis://127.0.0.1:6399 npm run dev        # terminal 2
REDIS_URL=redis://127.0.0.1:6399 npm run worker     # terminal 3
```

### Dead-letter queue & backoff

Job yang gagal **tidak** dibuang begitu saja:

1. Handler dicoba ulang dengan **backoff eksponensial** (250 ms → 500 ms → 1 s, dibatasi 5 s).
   Tanpa jeda, job yang gagal karena masalah sementara akan membebani sistem tepat saat ia tidak sehat.
2. Setelah semua percobaan habis, job disimpan di **dead-letter queue** beserta penyebab gagalnya.
3. Administrator dapat mengantrekan ulang atau membuangnya dari tab **Antrean & Worker** di `/admin`
   (`POST /api/v1/admin/queue`, `DELETE /api/v1/admin/queue`) — atau mencoba cepat lewat:

```bash
REDIS_URL=redis://127.0.0.1:6399 npm run demo:dead-letter
```

> Job ini sengaja tidak punya handler di proses worker, jadi berakhir di dead-letter —
> berguna untuk memperagakan siklus "gagal → antrekan ulang → buang" saat presentasi.

### Panel Antrean & Worker

`/admin` → tab **Antrean & Worker** menampilkan yang biasanya tak terlihat saat demo:

| Informasi | Gunanya |
|---|---|
| Backend antrean + status koneksi Redis | memastikan Redis benar-benar terpakai |
| Status worker (hidup/mati) | heartbeat ber-TTL; mati = job menumpuk |
| Tertunda / berjalan / selesai / gagal | kondisi operasional |
| Dead-letter queue | job gagal permanen + penyebabnya |
| Riwayat pekerjaan terakhir | jejak eksekusi terbaru |
| Jadwal otomatis | pola (harian 23:00 WIB / tiap 5 menit) dan kapan dijalankan berikutnya |

Hanya admin yang bisa mengakses (`requireUser('admin')`).

### Kapan job dijalankan

Endpoint `/api/v1/cron/daily-report` mendeteksi worker hidup lewat heartbeat
ber-TTL: bila ada, job diantrekan dan dibalas `202`; bila tidak, job dieksekusi
langsung dan dibalas `200` dengan hasil lengkap (perilaku lama).

> Di `docker compose`, service `worker` sudah otomatis berjalan bersama `app`.

---

## ✅ Testing

```bash
npm test              # 70 unit + integration test (Vitest)
npm run smoke         # 47 smoke test API end-to-end (butuh dev server)
npm run smoke:phase2  # 42 smoke test payment/notifikasi/PDF/SSE
npm run smoke:phase5  # 27 smoke test laporan terjadwal & audit log
npm run test:e2e      # 43 E2E test Playwright (build + server produksi otomatis)
npm run typecheck     # TypeScript strict, tanpa error
npm run lint          # ESLint (next/core-web-vitals)
npm run build         # production build
```

> Smoke test butuh dev server jalan di `npm run dev`. Smoke test & E2E idempoten:
> menjalankannya berulang pada database yang sama tetap lulus.

**Cakupan unit/integration test** (`tests/domain.test.ts` + `tests/phase2.test.ts` + `tests/phase6.test.ts`):

- Jurnal pembuka seimbang & seed master data lengkap
- Kalkulasi subtotal + service charge 5% + PPN 10%
- Penolakan pembayaran tunai kurang, menu nonaktif, booking bentrok, kapasitas kurang
- Potong stok sesuai resep BOM
- Jurnal double-entry seimbang setiap transaksi
- Konsistensi P&L ↔ Neraca ↔ Arus Kas
- Deposit 25% sebagai liabilitas; pembatalan + penalti → pendapatan
- Moving average saat GRN; penolakan GRN ganda & pengurangan melebihi stok
- Trial balance dan valuasi persediaan konsisten
- Signature webhook: menolak manipulasi nominal, menolak signature palsu
- Webhook duplikat idempotent (tidak double-credit)
- Webhook palsu tidak memblokir pembayaran sah (anti-DoS idempotency key)
- Stok fisik selalu sama dengan nilai buku di jurnal pada flow belum lunas -> lunas
- QRIS payload EMVCo + CRC16-CCITT
- Outbox notifikasi: render template, penerima kosong = failed, statistik kanal
- Receipt PDF valid (header %PDF-) dan 404 untuk struk tak ditemukan
- Klien RESP: SET/GET/DEL/EXISTS, sorted set, list, `RPOPLPUSH`, reply error `WRONGTYPE`, dan kegagalan koneksi
- Rate limiter in-memory ≡ Redis (kuota, jendela bergeser, reset, TTL)
- Antrean job: eksekusi inline, handler hilang, percobaan ulang, job gagal dihitung `failed`
- Worker Redis: job diproses & di-acknowledge, list `active` tidak menyisakan job
- Penjadwal: jadwal 23:00 WIB hanya memicu sekali lalu bergeser ke hari berikutnya
- Job domain lewat antrean: laporan harian idempotent, notifikasi terkirim, jurnal tetap seimbang
- Dead-letter queue: job gagal permanen tersimpan, bisa diantrekan ulang, lalu dibuang
- Retry memakai backoff eksponensial (jeda antar percobaan naik)
- Riwayat pekerjaan tersimpan untuk panel monitoring

> Redis tidak tersedia di mesin uji, jadi `tests/helpers/fake-redis.ts` menjalankan
> server RESP in-process. Jalur Redis **tidak** diuji lewat stub memoisasi —
> soket, protokol, dan parsing-nya benar-benar dijalankan.

**Cakupan E2E test** (`tests/e2e/`, Playwright + Chromium, locale id-ID / Asia/Jakarta):

| Spec | Cakupan |
|---|---|
| `auth.spec.ts` | Login 4 role, halaman terproteksi middleware, penolakan kredensial salah, guard RBAC per halaman, panel antrean job (khusus admin) |
| `customer.spec.ts` | Katalog, keranjang, checkout, struk, penolakan menu nonaktif |
| `pos-booking.spec.ts` | POS: shift, transaksi, void, Z-Report, struk 80mm. Kitchen: 3 kolom status, ubah status, hak akses. Reservasi: buat + deposit, denah, daftar |
| `inventory-reports.spec.ts` | Stok: alert menipis, PO, GRN. Laporan: P&L, neraca, ekspor CSV, hak akses |

> Server produksi dijalankan otomatis oleh Playwright dengan database terpisah
> (`data/e2e-restoran.db`), **direset pada setiap run** supaya hasil antar run
> tidak saling memengaruhi — database demo tidak pernah tersentuh.

---

## 📜 Perintah

| Perintah | Fungsi |
|---|---|
| `npm run dev` | Jalankan server pengembangan |
| `npm run worker` | Worker antrean job & penjadwal (butuh `REDIS_URL`) |
| `npm run redis:fake` | Redis palsu in-process (untuk mencoba jalur Redis tanpa Docker) |
| `npm run demo:dead-letter` | Membuat satu job gagal untuk memperagakan dead-letter queue |
| `npm run build` / `npm start` | Build & jalankan versi produksi |
| `npm test` | Jalankan test suite (70 test) |
| `npm run smoke` | Smoke test API end-to-end (47 check) |
| `npm run smoke:phase2` | Smoke test payment/notifikasi/PDF/SSE (42 check) |
| `npm run smoke:phase5` | Smoke test laporan terjadwal & audit log (27 check) |
| `npm run test:e2e` | E2E test Playwright (43 test lintas 5 modul + panel admin) |
| `npm run typecheck` | Cek tipe TypeScript |
| `npm run lint` | ESLint (`next/core-web-vitals`) |
| `npm run db:seed` | Isi data awal |
| `npm run db:status` | Ringkasan isi database |
| `npm run db:reset` | Kosongkan & buat ulang database |
| `npm run backup` | Buat arsip ZIP seluruh source + snapshot database |
| `npm run backup:verify` | Verifikasi integritas arsip (CRC32 + kelengkapan) |
| `npm run icons` | Generate ikon PWA (192 & 512 px) |

> Catatan: `db:reset` hanya menghapus file yang ditunjuk `DATABASE_FILE` (beserta
> `-wal`/`-shm`), bukan seluruh folder `data/`. Bila file sedang terkunci
> (dev server berjalan di Windows), skrip beralih ke mode *truncate + seed ulang*;
> hentikan server untuk reset yang bersih.

---

## 🎓 Catatan Teknis untuk Presentasi

**Kenapa SQLite, bukan PostgreSQL?**
Arsitektur target pada blueprint adalah PostgreSQL + Redis + MinIO dalam monorepo. Untuk keperluan
demo tugas, SQLite (file lokal) dipilih agar **tidak perlu Docker** — namun seluruh SQL yang dipakai
portabel, dan migrasi cukup mengganti driver + DDL.

**PPN 10% atau 11%?**
Implementasi memakai **PPN 10%** (`TAX_RATE = 0.1` di `src/lib/utils.ts`) karena jasa boga / restoran
dikenai PPN 10% — bukan 11% (yang berlaku untuk barang luxury). Semua label di UI, struk, dan
laporan sudah konsisten 10%.
**Pajak vs Service Charge**
Service charge 5% diperlakukan sebagai **pendapatan** (akun 4-100), sedangkan PPN dicatat sebagai
**kewajiban** (akun 2-100) — keduanya bukan beban, sehingga tidak mengurangi laba bersih.

**Neraca dijamin seimbang**
Nilai persediaan pada jurnal selalu berasal dari nilai fisiknya (`sum(quantity * unit_cost)`), dan setiap
transaksi selalu menghasilkan pasangan debit-kredit. Ini diverifikasi otomatis oleh assertion `balanced`
pada laporan serta oleh test suite.

**Redis opsional, bukan wajib**
Rate limiter dan antrean job memakai Redis bila `REDIS_URL` disetel; bila kosong, keduanya
otomatis memakai implementasi in-memory dengan antarmuka yang sama persis. Ini alasan
`src/server/infra/redis.ts` menulis protokol RESP sendiri — agar prototipe tetap bisa
didemokan tanpa Docker, tanpa mengorbankan jalur produksi.

**Kenapa laporan harian tidak butuh cron eksternal?**
`npm run worker` menjalankan penjadwal sendiri (tiap 30 detik memeriksa schedule yang jatuh
tempo; laporan harian pada 23:00 WIB). Endpoint cron tetap tersedia untuk eksekusi manual,
dan `generateAndDispatchDailyReport` yang idempotent per tanggal tetap menjadi pagar
ganda kalau cron lama dan worker kebetulan jalan bersamaan.

**Peta jalan ke production** (sesuai blueprint): PostgreSQL + Prisma/TypeORM, NestJS sebagai backend
terpisah, Socket.io untuk KDS realtime, Midtrans/Xendit untuk payment gateway, BullMQ di atas
Redis (antarmuka `Queue` di `src/server/queue/queue.ts` sudah siap), Docker Compose + CI/CD.

---

*Prototype coursework Semester 3 — Pemrograman Web*
