---
paths:
  - "packages/**"
---

# API クライアント（`packages/api-client`）

理由：[ADR-0006](../../docs/adr/0006-generate-api-client-from-openapi.md)

- `openapi.json` と `src/client/` は生成物なので、手で直さない。作り直しは、リポジトリのルートで `pnpm api-client:generate` を動かす（api の OpenAPI の書き出しと、クライアントの生成をまとめて動かす）。生成物もコミットする（CI でずれを確かめる）
- 生成の設定は `openapi-ts.config.ts`。Hey API（`@hey-api/openapi-ts`）は 0.x なので、版を完全に固定する。版を上げたら生成し直し、生成物の差分を確かめる
- TypeScript は 6。Hey API が生成に TypeScript の JS の API を使い、TypeScript 7 にはその API がないため（1つにまとめるのは #28）
- 使う側（`apps/web`）は、`@sans/api-client`（SDK・型）と `@sans/api-client/react-query`（TanStack Query のオプション）から import する
