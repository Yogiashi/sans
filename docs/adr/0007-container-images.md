# ADR-0007: コンテナイメージの作り方

- 状態：採用
- 日付：2026-12-06
- 関連：#35、[イメージのルール](../../.claude/rules/docker.md)、[ADR-0003](0003-use-dev-container.md)

## 背景
api（FastAPI）と web（nginx で React を配信）は、コンテナとしてデプロイする。デプロイの前に次を決める必要があった。
- イメージの作り方
- イメージに入れてはいけないものの防ぎ方
- 版の固定の仕方

## 決定
- **ビルドの文脈**：リポジトリのルート（`docker build -f apps/<api|web>/Dockerfile .`）
  - api は `.python-version`（ルートのファイル）を、web は pnpm のワークスペース（ルートの `package.json`・`pnpm-lock.yaml`）を使うため
- **イメージに入れるもの**：Dockerfile ごとの `Dockerfile.dockerignore` を許可リストで書く
  - いったん全部（`*`）を外し、要るファイルだけを `!` で戻す
  - CI でイメージの中に `.private`・`.env`・`.git` がないことを確かめる
- **api の Python**：`debian:trixie-slim` の上で、uv が `.python-version` から入れる。入れた Python と `.venv` を実行用の段階にコピーする
- **web**：node の段階で pnpm install とビルドを行い、公式の `nginx` のイメージで配信する
  - `/api/` だけを環境変数 `API_UPSTREAM`（既定は `http://api`）に中継し、それ以外は `index.html` に戻す（SPA）
  - nginx の版を応答に出さない
- **動くユーザー**：どちらも root 以外。nginx は 8080 番で待ち受ける。アプリのファイルは root の所有にし、動くユーザーからは書き換えられないようにする
- **版の固定**：土台のイメージはタグと digest で固定する
  - api のイメージの uv の版は `.devcontainer/Dockerfile` と同じにし、CI で食い違いを止める
- **ローカルでの確認**：Dev Container の中では行わない。コンテナの外（WSL）で `docker build` する（手順は `docs/guides/setup.md`）

## 理由
- 許可リストにすると、ルートに非公開のファイル（`.private/` など）や `.env` が増えても、イメージに入らない。入れないものを並べる書き方では、新しいファイルを書き足し忘れると入ってしまう
- pyproject の `python-preference = "only-managed"` のため、公式の Python のイメージを使っても uv はそこの Python を使わずに入れ直す。uv が入れると、Dev Container・CI と同じ Python のビルドになる
- root 以外で動かすと、アプリに脆弱性があったときに、コンテナの中でできることが限られる
- root 以外で動く nginx のイメージ（`nginxinc/nginx-unprivileged`）は、修正版の取り込みが公式のイメージより遅れていた（調べた時点で 1.30.6。公式は 1.30.8）。そのため公式のイメージを Dockerfile で root 以外にする
- digest で固定すると、同じタグの中身が差し替わってもビルドが変わらない（Actions を SHA で固定するのと同じ考え方）。上げるのは Dependabot に任せる
- Dev Container に Docker を入れると、PC の Docker のソケットを渡すことになる（ADR-0003 で避けた）

## 検討した他の案
- 文脈を `apps/api`・`apps/web` にする：ルートのファイル（`.python-version`、pnpm のワークスペース）を使えない
- 入れないものを並べる `.dockerignore`：書き足し忘れると、非公開のファイルがイメージに入る
- 公式の `python` のイメージ：uv が Python を入れ直すので、二重になる
- uv の版をビルドのときの引数で渡す：ローカルのビルドと CD で毎回渡す必要がある
- Dev Container に docker-outside-of-docker の Feature を足す：PC の Docker のソケットを渡すことになる

## 影響
- イメージに新しいファイルが要るときは、`Dockerfile.dockerignore` に許可を足す必要がある。足し忘れるとビルドで失敗するので、気づける
- uv の版は2か所（`.devcontainer/Dockerfile` と `apps/api/Dockerfile`）に書く。食い違うと CI で止まる
- **認証（Google のログイン）の PR で見直す**：nginx から `X-Forwarded-Proto` などを api に渡し、api（uvicorn）がそれを信頼する設定が要る見込み（Cookie の Secure や、リダイレクトの URL を正しく作るため）
