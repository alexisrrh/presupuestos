import { defineConfig } from '@playwright/test'

export default defineConfig({
  testDir: './tests/e2e',
  timeout: 45_000,
  forbidOnly: true,
  retries: 0,
  workers: 1,
  reporter: [['list']],
  use: {
    baseURL: globalThis.process?.env.E2E_BASE_URL || 'http://127.0.0.1:5173',
    browserName: 'chromium',
    ...(globalThis.process?.env.E2E_CHANNEL ? { channel: globalThis.process.env.E2E_CHANNEL } : {}),
    headless: true,
    screenshot: 'only-on-failure',
  },
  webServer: globalThis.process?.env.E2E_BASE_URL ? undefined : {
    command: 'node .local/priteca-e2e/serve-dist.mjs',
    url: 'http://127.0.0.1:5173',
    reuseExistingServer: false,
    timeout: 30_000,
  },
})
