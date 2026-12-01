# 🍽️ Restoran Nusantara

**Sistem Informasi Restoran Terintegrasi** — prototype aplikasi web untuk tugas Pemrograman Web semester 3.

Pelanggan memindai barcode meja, memesan, dan membayar; pesanan langsung masuk ke dapur, sementara kasir, reservasi, stok bahan baku, dan laporan keuangan saling terhubung dalam satu sistem dengan jurnal double-entry yang selalu seimbang.

## Modul

| Modul | Halaman | Fitur utama |
|---|---|---|
| Customer Portal | `/customer` | Scan barcode meja, katalog, keranjang, checkout, struk digital, tracking pesanan |
| POS / Kasir | `/pos` | Shift kasir, transaksi, void, Z-Report, struk 80mm + PDF |
| Kitchen Display | `/kitchen` | 3 kolom status, timer, update realtime via SSE |
| Reservasi | `/booking` | Ketersediaan slot, denah meja, deposit 25%, QR e-ticket, check-in, refund |
| Stok & Bahan Baku | `/inventory` | Alert stok/kedaluwarsa, PO, GRN (moving average), stock opname, resep HPP |
| Laporan Keuangan | `/reports` | P&L, Neraca, Arus Kas, penjualan, Buku Besar, PPN, ekspor CSV |
| Payment Gateway | `/pay/[token]` | QRIS, debit, kredit, VA, tunai; webhook HMAC-SHA512 + idempotensi |
| Notifikasi | `/notifications` | Outbox email/SMS/WhatsApp + monitor gateway |
| Admin | `/admin` | RBAC, audit log, panel antrean job & dead-letter |
| PWA & Offline | `/offline` | Install ke home screen, keranjang IndexedDB, antrean pesanan offline |

## Teknologi

Next.js 14 (App Router) · TypeScript strict · Tailwind CSS · SQLite (`better-sqlite3`) · JWT HS256 + scrypt · Server-Sent Events · Redis opsional (rate limiter + antrean job, fallback in-memory) · Vitest + Playwright · Docker + GitHub Actions.

## Menjalankan

```bash
npm install
npm run db:seed
npm run dev
```

Buka http://localhost:3000. Database juga ter-seed otomatis saat aplikasi pertama kali diakses.

> **Windows / PowerShell:** gunakan `npm.cmd` (PowerShell memblokir `npm.ps1`). Disarankan Node 20 LTS karena `better-sqlite3` membutuhkan binary native.

### Akun demo

| Username | Password | Role |
|---|---|---|
| `admin` | `admin123` | Administrator |
| `manager` | `manager123` | Manager |
| `kasir` | `kasir123` | Kasir |
| `customer` | `customer123` | Customer |

## Status verifikasi

| Pemeriksaan | Hasil |
|---|---|
| `npm run typecheck` | 0 error |
| `npm run lint` | 0 warning / 0 error |
| `npm test` | 70 / 70 lulus |
| `npm run build` | sukses |
| `npm run smoke` + `phase2` + `phase5` | 116 / 116 lulus |
| `npm run test:e2e` | 43 / 43 lulus |

Health check: `GET /api/health` (database, keseimbangan jurnal, SSE, memori, uptime).

## Struktur

```
src/
├── app/          # halaman + REST API Route Handlers
├── components/   # AppShell, UI kit, Receipt, FloorMap, panel admin
├── lib/          # state, API client, realtime, keranjang offline
├── server/       # auth, db, http, infra (Redis), queue, services
├── types/
└── middleware.ts
tests/            # Vitest (unit/integration) + Playwright E2E
scripts/          # seed, smoke test, worker, backup
docs/             # dokumentasi lengkap & catatan progres
```

## Dokumentasi

- [Dokumentasi lengkap](docs/DOKUMENTASI-LENGKAP.md) — arsitektur, API, keamanan, skema DB, deployment
- [Progress & catatan bug](docs/PROGRESS.md) — status per phase dan daftar perbaikan
- [Blueprint aplikasi](blueprint-aplikasi-restoran.md)

## Deployment

```bash
docker compose up --build
```

Stack: app + worker + PostgreSQL 16 + Redis 7 + MinIO, dengan Nginx TLS dan override produksi di `docker-compose.prod.yml`. CI/CD ada di `.github/workflows/`.
