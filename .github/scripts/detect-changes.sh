#!/usr/bin/env bash
# CI のどのジョブを動かすかを、変更されたファイルから決めて GITHUB_OUTPUT に書く。
# on: にパスのフィルターを書くと、スキップされた必須チェックが保留中のまま残るため、ジョブの中で判定する
# 使い方：detect-changes.sh <イベント名> <PR の base の SHA>
set -euo pipefail

event="${1:-}"
base_sha="${2:-}"
output="${GITHUB_OUTPUT:-/dev/stdout}"

write_all() {
  {
    echo "api=true"
    echo "web=true"
    echo "e2e=true"
  } >> "${output}"
}

# main への push などでは、すべて動かす
if [ "${event}" != "pull_request" ]; then
  echo "PR ではないため、すべてのジョブを動かす"
  write_all
  exit 0
fi

# base のコミットがないと差分を取れない。取り違えてスキップするより、すべて動かす
if ! git cat-file -e "${base_sha}^{commit}" 2>/dev/null; then
  echo "::warning::base のコミット（${base_sha}）が取得できていないため、すべてのジョブを動かす"
  write_all
  exit 0
fi

changed="$(git diff --name-only "${base_sha}...HEAD")"
echo "変更されたファイル："
echo "${changed}"

matches() {
  grep -qE "$1" <<< "${changed}"
}

# ワークフローとこのスクリプトが変わったら、すべて動かす
common='^\.github/(workflows|scripts)/'
# web のジョブは、ルートの ESLint・Prettier で e2e のファイルも確かめるため、e2e/ とルートの設定ファイル（Playwright の設定を含む）も含める。
# Prettier の設定とルートの tsconfig は今はないが、置いたときに判定から漏れないよう先に入れておく
web='^(apps/web/|e2e/|packages/|package\.json$|pnpm-lock\.yaml$|pnpm-workspace\.yaml$|eslint\.config\.ts$|playwright\.config\.ts$|\.prettierignore$|\.prettierrc|prettier\.config\.|tsconfig[^/]*\.json$)'

api=false
web_changed=false
e2e=false
if matches "${common}"; then
  write_all
  exit 0
fi
# openapi.json を手で直したときも、api のジョブで書き出したものと比べる
if matches '^(apps/api/|packages/api-client/openapi\.json$|\.python-version$|\.devcontainer/Dockerfile$)'; then api=true; fi
# web が変われば E2E の結果も変わり、e2e のファイルの lint は web のジョブで動くため、同じ条件にする
if matches "${web}"; then
  web_changed=true
  e2e=true
fi

{
  echo "api=${api}"
  echo "web=${web_changed}"
  echo "e2e=${e2e}"
} >> "${output}"
