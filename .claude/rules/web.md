---
paths:
  - "apps/web/**"
  - "e2e/**"
  - "eslint.config.ts"
  - "playwright.config.ts"
---

# web（React）と E2E

## 構成
- 画面は `apps/web/src/routes/` のファイルで定義する（TanStack Router）。`src/routeTree.gen.ts` は生成物なので手で直さない。ルートを足したら `pnpm --filter @sans/web routes:generate` で作り直してコミットする（CI で食い違いを確かめる）
- `src/components/ui/` は shadcn/ui の CLI（`pnpm dlx shadcn add`）で足す
- `src/lib/utils.ts`（shadcn/ui の `cn()`）は、「`utils/` を作らない」の例外。このルールは api のもので、shadcn/ui の CLI がこの場所を前提にしているため。ほかの処理をここに足さない
- 通信は、テストでは MSW（`src/mocks/handlers.ts`）で差し替える。モックしていない通信はテストを失敗させる
- E2E（`e2e/`）は、ビルドしたものを配信して Chromium（デスクトップ）と WebKit（iPhone の画面）で確かめる。実行は `pnpm e2e`
- Playwright の設定はルートの `playwright.config.ts`（`testDir` は `e2e/tests`）。Playwright CLI のスキルはルートで `npx playwright test` を動かすため、`e2e/` に移さない（移すと Vitest のテストまで読み込む）

## TypeScript の版
- 型チェック（`pnpm --filter @sans/web typecheck`）は `apps/web` の TypeScript 7
- ESLint（typescript-eslint）と e2e の型チェックは、リポジトリの根の TypeScript 6。typescript-eslint が TypeScript 6.0 までにしか対応していないため（1つにまとめるのは #28）

## PWA
- ホーム画面に追加できるだけ。`public/manifest.webmanifest` とアイコンを置き、Service Worker は登録しない（Chrome・Edge はメニューからのインストールに Service Worker が要らず、オフライン対応もしないため）
- アイコンは `public/icon.svg` から `pnpm --filter @sans/web pwa:icons` で作る

## 大きさと複雑さ
| 確かめるもの | 上限 | 道具 |
|---|---|---|
| ファイルの行数（空行・コメントも数える） | 500行 | ESLint の `max-lines` |
| 関数の行数（空行・コメントは数えない。テストは除く） | 50行 | ESLint の `max-lines-per-function` |
| 関数の複雑さ（循環的複雑度） | 10 | ESLint の `complexity` |

上限に当たったら、上限を上げたり規則を外したりせず、関数・ファイルを分ける。api の300行の警告は、ESLint の1つの規則で警告と失敗の2段にできないため、web にはない（まとめるかは #27）。

## ESLint の規則
設定は `eslint.config.ts`（apps/web・e2e・packages、ルートの `playwright.config.ts`）。

| 規則 | 理由 |
|---|---|
| `@eslint/js` recommended | 未使用の変数など、ほぼ確実なバグ |
| typescript-eslint recommendedTypeChecked | 型の情報を使う規則。await し忘れた Promise（`no-floating-promises` など）を止める |
| react-hooks recommended | フックの規則と、React Compiler が最適化できない書き方（純粋さ、ref、描画中の setState など） |
| react-refresh `only-export-components` | 開発中の画面の自動更新が効かなくなるのを防ぐ。`src/routes/`（TanStack Router のプラグインが扱う）と `src/components/ui/`（shadcn/ui の決まった形）では外す |
| @tanstack/eslint-plugin-query・router | TanStack Query のクエリのキーの書き漏らし、TanStack Router の項目の順番（型の推論が効かなくなる）など |
| 大きさと複雑さ | 上の表 |
| unicorn `filename-case` | ファイル名を kebab-case にする。TanStack Router の決まった名前（`__root`、`$` で始まるもの）は除く |
| `dangerouslySetInnerHTML` の禁止（`no-restricted-syntax`） | XSS の原因になる。どうしても必要なら、理由を書いてその行だけ外す |
| eslint-config-prettier | 整形は Prettier に任せる |

採らない規則：eslint-plugin-jsx-a11y（ESLint 10 に対応していない。アクセシビリティの確認は #29）。

規則を外すときは、`eslint.config.ts` に理由を書いて範囲を絞って外す。

## Prettier
- 対象は `apps/web`・`e2e`・`packages` と `eslint.config.ts`・`playwright.config.ts` だけ。`docs/` などの Markdown は、日本語の表が書き換わるため整形しない
- 設定は既定のまま。対象から外すファイルは `.prettierignore`
