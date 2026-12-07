# syntax=docker/dockerfile:1
# web のイメージ。ビルドの文脈はリポジトリのルート（docker build -f apps/web/Dockerfile .）。
# 決めたことと理由は docs/adr/0007-container-images.md

# --- ビルドの段階
FROM node:26.14.0-trixie-slim@sha256:0266f6c9d930c7e62881a56f737231ea23fc02b0e96703da0784a09032f71389 AS build
WORKDIR /repo
# pnpm の版は package.json の packageManager から読む（post-create.sh と同じ）
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN npm install -g "$(node -p 'require("./package.json").packageManager')"
COPY apps/web/package.json apps/web/
COPY packages/api-client/package.json packages/api-client/
# web の依存だけを入れる。ルートの prepare（prek のフックを入れる）は git がないので動かさない
RUN pnpm install --frozen-lockfile --filter @sans/web --ignore-scripts
COPY apps/web apps/web
COPY packages/api-client packages/api-client
RUN pnpm --filter @sans/web build

# --- 配信の段階
FROM nginx:1.31.0-alpine@sha256:2f07d83bf561b506400dc183b1b2003803e39efbd22451f848adaba14d28c7c7
# root 以外（nginx のユーザー）で動かすため、pid の場所・キャッシュ・設定の書き出し先を書けるようにする。
# 設定の書き出し先（conf.d）は、起動時にテンプレートの環境変数を埋めるのに使う
RUN sed -i -e '/^user /d' -e 's|^pid .*|pid /tmp/nginx.pid;|' /etc/nginx/nginx.conf \
    && rm /etc/nginx/conf.d/default.conf \
    && chown -R nginx:nginx /var/cache/nginx /etc/nginx/conf.d
COPY apps/web/nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /repo/apps/web/dist /usr/share/nginx/html
# 中継先。Container Apps では、内部の ingress（80番）が api の 8000 番に渡す
ENV API_UPSTREAM=http://api
USER nginx
EXPOSE 8080
