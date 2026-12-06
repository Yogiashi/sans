// E2E（e2e/tests）の設定。ルートで -c なしの playwright test を動かしても、Vitest のテストを読まないようにルートに置く
import { defineConfig, devices } from "@playwright/test";

const PORT = 4173;
const isCI = !!process.env.CI;

export default defineConfig({
  testDir: "./e2e/tests",
  fullyParallel: true,
  forbidOnly: isCI,
  retries: isCI ? 1 : 0,
  reporter: isCI ? [["github"], ["html", { open: "never" }]] : "list",
  use: {
    baseURL: `http://localhost:${PORT}`,
    trace: "on-first-retry",
  },
  projects: [
    { name: "chromium", use: { ...devices["Desktop Chrome"] } },
    // iPhone の Safari で使うため、WebKit はスマホの画面で動かす
    { name: "webkit", use: { ...devices["iPhone 15"] } },
  ],
  // 本番と同じビルドの成果物を配信して確かめる
  webServer: {
    command: `pnpm --filter @sans/web build && pnpm --filter @sans/web preview --port ${PORT} --strictPort`,
    url: `http://localhost:${PORT}`,
    reuseExistingServer: !isCI,
    timeout: 120_000,
  },
});
