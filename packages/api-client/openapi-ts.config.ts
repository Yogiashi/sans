// API クライアントの生成の設定。生成の流れと理由は docs/adr/0006-generate-api-client-from-openapi.md
import { defineConfig } from "@hey-api/openapi-ts";

export default defineConfig({
  // apps/api/scripts/export_openapi.py が書き出す
  input: "./openapi.json",
  output: "./src/client",
  plugins: [
    "@hey-api/client-fetch",
    "@hey-api/typescript",
    "@hey-api/sdk",
    "@tanstack/react-query",
  ],
});
