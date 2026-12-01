import { defineConfig, devices } from '@playwright/test';

const PORT = process.env.E2E_PORT ?? '3100';
const BASE_URL = `http://127.0.0.1:${PORT}`;

/**
 * Konfigurasi E2E (Playwright).
 *
 * Server produksi dijalankan otomatis oleh `webServer`, bukan `next dev`,
 * supaya hasil pengujian mendekati kondisi deployment sebenarnya.
 * Database memakai file terpisah (E2E_DB_FILE) agar data demo tidak tersentuh.
 *
 * Database E2E **direset sebelum server start**. Tanpa itu, setiap run menumpuk
 * transaksi & reservasi pada file yang sama; setelah cukup banyak run, slot
 * reservasi penuh dan Assertions laporan mulai gagal — bukan karena ada bug,
 * tapi karena data uji sudah tercemar.
 */
export default defineConfig({
  testDir: './tests/e2e',
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  timeout: 60_000,
  // Data laporan dimuat di sisi klien (useStore → REST API), dan tabel buku
  // besar merender ratusan baris. Saat server produksi baru dijalankan (cold
  // start setelah build), 10 detik kadang belum cukup — memicu test gagal
  // palsu. Timeoutexpect yang lebih longgar anticipating hal ini.
  expect: { timeout: 20_000 },
  reporter: process.env.CI
    ? [['github'], ['html', { open: 'never' }], ['list']]
    : [['list']],

  use: {
    baseURL: BASE_URL,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'off',
    actionTimeout: 15_000,
    locale: 'id-ID',
    timezoneId: 'Asia/Jakarta',
  },

  projects: [
    { name: 'chromium', use: { ...devices['Desktop Chrome'] } },
    // Aktifkan bila browser sudah terpasang:
    // npx playwright install chromium
    // { name: 'mobile', use: { ...devices['Pixel 5'] } },
  ],

  webServer: {
    // `db.ts reset` hanya menghapus file yang ditunjuk DATABASE_FILE (bukan
    // seluruh folder data/), sehingga database demo aman.
    command: `npm run build && npx tsx scripts/db.ts reset && npx tsx scripts/db.ts seed && npx next start -p ${PORT}`,
    url: `${BASE_URL}/api/health`,
    reuseExistingServer: !process.env.CI,
    timeout: 300_000,
    stdout: 'pipe',
    stderr: 'pipe',
    env: {
      NODE_ENV: 'production',
      DATABASE_FILE: 'data/e2e-restoran.db',
      JWT_SECRET: 'e2e-secret-key-for-testing-only-minimum-32chars',
      PAYMENT_GATEWAY_SECRET: 'e2e-payment-secret',
      CRON_SECRET: 'e2e-cron-secret',
    },
  },
});