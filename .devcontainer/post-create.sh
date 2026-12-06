#!/usr/bin/env bash
# コンテナを作ったときに1回だけ動く。ツールのバージョンは .python-version と package.json から読む
set -euo pipefail
cd "$(dirname "$0")/.."

# 名前付きボリュームをワークスペースの中にマウントすると root の所有で作られるため
sudo chown vscode:vscode node_modules

# git のグローバルの設定は GIT_CONFIG_GLOBAL で名前付きボリュームの中に固定している。読み取りでエラーにならないよう空のファイルを作る
touch "${GIT_CONFIG_GLOBAL}"

uv python install

# Feature が入れた Node は、pnpm と Claude Code を入れるためだけに使う。
# プロジェクトの Node は package.json の devEngines.runtime の版を pnpm が入れる
pnpm_spec="$(node -p 'require("./package.json").packageManager')"
npm install -g "${pnpm_spec}"

# package.json の prepare で、prek のフック（pre-commit・commit-msg）も入る。
# node_modules（名前付きボリューム）が揃っていると、pnpm は prepare ごと省くため、ここでは省かせない
pnpm install --frozen-lockfile --config.optimistic-repeat-install=false

echo "--- インストールしたツール"
uv --version
uv run --no-project python --version
echo "pnpm $(pnpm --version)"
echo "node（プロジェクト用） $(pnpm exec node --version)"
pnpm exec prek --version
terraform version | head -1
az version --query '"azure-cli"' -o tsv | sed 's/^/azure-cli /'
claude --version
