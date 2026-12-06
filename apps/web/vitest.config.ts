import { defineConfig, mergeConfig } from "vitest/config";

import viteConfig from "./vite.config";

// アプリと同じ Vite の設定（React Compiler・@/ の別名など）でテストする
export default mergeConfig(
  viteConfig,
  defineConfig({
    test: {
      environment: "jsdom",
      setupFiles: ["./src/test/setup.ts"],
      include: ["src/**/*.test.{ts,tsx}"],
    },
  }),
);
