# syntax=docker/dockerfile:1
# api のイメージ。ビルドの文脈はリポジトリのルート（docker build -f apps/api/Dockerfile .）。
# 決めたことと理由は docs/adr/0007-container-images.md

# uv の版は .devcontainer/Dockerfile と同じにする（CI の images のジョブで確かめる）
FROM ghcr.io/astral-sh/uv:0.13.13@sha256:b22461f453ec935bce4a4c3f81f6a0b108868936a28d19ba268187a561bb27af AS uv

# --- 依存と Python を入れる段階
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS build
COPY --from=uv /uv /usr/local/bin/uv
# Python は uv が .python-version から入れる（pyproject の python-preference = "only-managed" のため、
# Dev Container・CI と同じビルドになる）。実行用の段階に同じ場所でコピーする
ENV UV_PYTHON_INSTALL_DIR=/python \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy
WORKDIR /app
COPY .python-version apps/api/pyproject.toml apps/api/uv.lock ./
# 依存はコードより先に入れ、コードだけを変えたときにこの層のキャッシュを使う
RUN --mount=type=cache,target=/root/.cache/uv \
    uv python install \
    && uv sync --locked --no-dev
COPY apps/api/alembic.ini ./
COPY apps/api/migrations ./migrations
COPY apps/api/app ./app

# --- 実行用の段階
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
# 外部の API や DB に TLS でつなぐときの証明書の確かめに使う
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --no-create-home app
COPY --from=build /python /python
# ファイルは root の所有のままにし、動くユーザーからは書き換えられないようにする
COPY --from=build /app /app
WORKDIR /app
ENV PATH="/app/.venv/bin:${PATH}" \
    PYTHONUNBUFFERED=1
USER app
EXPOSE 8000
# 起動するアプリは pyproject.toml の [tool.fastapi] の entrypoint
CMD ["fastapi", "run", "--host", "0.0.0.0", "--port", "8000"]
