# ADR-0006: API クライアントを OpenAPI から生成し、生成物をコミットする

- 状態：採用
- 日付：2026-12-06
- 関連：#35、[API クライアントのルール](../../.claude/rules/api-client.md)

## 背景
フロントエンドは api の応答の型を使う。型を手で書き写すと、api を変えたときに食い違っても気づけない。
API の型の正本をバックエンド（FastAPI の Pydantic のスキーマ）の1か所にし、食い違いを CI で止めたい。

## 決定
- api の OpenAPI の定義を、`apps/api/scripts/export_openapi.py` で `packages/api-client/openapi.json` に書き出す。サーバーは起動せず、アプリから直接作る
- `packages/api-client` で、Hey API（`@hey-api/openapi-ts`）が `openapi.json` から次を `src/client/` に生成する
  - fetch のクライアント
  - 型
  - SDK
  - TanStack Query のオプション
- `openapi.json` と生成物はどちらもコミットする。作り直しは `pnpm api-client:generate` でまとめて動かす
- CI で2段に分けてずれを確かめる
  - api のジョブ：書き出し直した `openapi.json` が、コミットしたものと同じか
  - web のジョブ：生成し直したクライアントが、コミットしたものと同じか
- OpenAPI の operationId は関数名にする（SDK の関数名になるため）。重複したら書き出しで止める
- Hey API は 0.x で、版が上がると生成物が変わることがあるため、版を完全に固定する

## 理由
- 生成物をコミットすると、PR の差分で「api の変更がフロントエンドの型にどう効くか」が見える。web のビルドやイメージの作成で、Python を動かさずに済む
- 段を分けると、各ジョブが自分の道具（uv・pnpm）だけで動く。どちらの書き出し・生成を忘れたかも分かる
- サーバーを起動しないで書き出すので、`/openapi.json` を公開しない設定（`API_DOCS_ENABLED` が false）のままでよい

## 検討した他の案
- 生成物をコミットせず、ビルドのたびに生成する：web のビルド・イメージの作成に Python と api の依存が要る。差分でも変化が見えない
- 起動したサーバーの `/openapi.json` から生成する：書き出しにサーバーと DB の起動が要り、ドキュメントを公開する設定にする必要がある
- 型を手で書く：api を変えたときの食い違いに気づけない

## 影響
- api のスキーマを変えたら、`pnpm api-client:generate` を動かして生成物もコミットする必要がある。忘れたら CI で止まる
- Hey API は生成に TypeScript の JS の API を使い、TypeScript 7 にはその API がない。そのため `packages/api-client` は TypeScript 6 を使う（1つにまとめるのは #28）
- 書き出しで `app.main` を import するため、DB の設定（ローカルでは `apps/api/.env`）が要る
