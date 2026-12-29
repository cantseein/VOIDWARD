import { defineConfig } from '@playwright/test';

const port = Number(process.env.VOIDWARD_TEST_PORT ?? 4179);
const url = `http://127.0.0.1:${port}`;

export default defineConfig({
  testDir: 'tests/e2e',
  outputDir: 'test-results/e2e',
  workers: 1,
  timeout: 45_000,
  use: {
    baseURL: url,
    launchOptions: {
      ...(process.env.VOIDWARD_BROWSER_PATH ? { executablePath: process.env.VOIDWARD_BROWSER_PATH } : {}),
      args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
    },
    trace: 'retain-on-failure',
  },
  webServer: {
    command: `node node_modules/vite/bin/vite.js --host 127.0.0.1 --port ${port} --strictPort --bypass-lock`,
    url,
    reuseExistingServer: !process.env.CI,
  },
});
