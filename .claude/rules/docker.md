---
paths:
  - "**/Dockerfile"
  - "**/Dockerfile.dockerignore"
  - "apps/web/nginx/**"
---

# コンテナイメージ

理由：[ADR-0007](../../docs/adr/0007-container-images.md)

- ビルドの文脈はリポジトリのルート（`docker build -f apps/<api|web>/Dockerfile .`）
- `Dockerfile.dockerignore` は許可リスト。いったん全部を外し、要るものだけを `!` で戻す。入れないものを並べる書き方にしない（`.private/` や `.env` が入らないようにするため）
- イメージに新しいファイルが要るときは、`Dockerfile.dockerignore` に許可を足す
- root 以外のユーザーで動かす。アプリのファイルは root の所有のままにする
- 土台のイメージはタグと digest で固定する。api の uv の版は `.devcontainer/Dockerfile` と同じにする（CI で確かめる）
- web の nginx が api に中継するのは `/api/` だけ。中継先は環境変数 `API_UPSTREAM`
- 認証（Google のログイン）の PR で、nginx から `X-Forwarded-Proto` などを渡し、api がそれを信頼する設定を見直す
- Dev Container の中では docker を使えない（Docker のソケットを渡さないため）。ローカルで試すときは、コンテナの外（WSL）で `docker build` する（`docs/guides/setup.md`）
