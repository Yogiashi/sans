#!/usr/bin/env bash
# PR の本体のコードの行数（追加＋削除）を数え、上限を超えたら警告する。止めない。
# 数えるもの・数えないものと理由は docs/adr/0009-duplication-and-pr-size-checks.md
# 使い方：check-pr-size.sh <PR の base の SHA>
set -euo pipefail

base_sha="${1:?PR の base の SHA を渡す}"
limit=400
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"

# 数える場所。infra/ はまだないが、作ったときに数え忘れないよう先に入れておく
counted='^(apps|packages|infra)/'
# 数えないもの（テスト、生成物、ロックファイル）。テストのパターンの正本は .claude/hooks/stop-check.sh の
# api_test_re・web_test_re・e2e_test_re で、ここはそれに合わせる
excluded='(^apps/api/tests/|^apps/web/src/(test|mocks)/|\.test\.tsx?$|\.spec\.ts$|^packages/api-client/src/client/|\.gen\.ts$|^packages/api-client/openapi\.json$|^apps/api/migrations/versions/|(^|/)(uv\.lock|pnpm-lock\.yaml|devcontainer-lock\.json|\.terraform\.lock\.hcl)$)'

if ! git cat-file -e "${base_sha}^{commit}" 2>/dev/null; then
  echo "::error::base のコミット（${base_sha}）が取得できていない"
  exit 1
fi

# 先に変数に入れる。プロセス置換（< <(git diff …)）では、git diff が失敗しても set -e で止まらず、0行として成功してしまうため。
# --no-renames：付けないと、名前を変えたファイルのパスが {old => new} の形になり、除外の判定ができない。
# 付けると、名前を変えたファイルは削除と追加として数えられ、行数が多めに出る（警告だけなので許容する）
numstat="$(git diff --numstat --no-renames "${base_sha}...HEAD")"

total=0
skipped=0
rows=""
while IFS=$'\t' read -r added deleted path; do
  # 差分がないときの空の行
  if [ -z "${path:-}" ]; then continue; fi
  # バイナリのファイルは "-" になるので数えない
  if [ "${added}" = "-" ]; then continue; fi
  lines=$((added + deleted))
  if ! grep -qE "${counted}" <<< "${path}"; then continue; fi
  if grep -qE "${excluded}" <<< "${path}"; then
    skipped=$((skipped + lines))
    continue
  fi
  total=$((total + lines))
  rows+="${lines}"$'\t'"${path}"$'\n'
done <<< "${numstat}"

echo "本体のコードの行数（追加＋削除）：${total}（上限 ${limit}）。数えなかったテスト・生成物・ロックファイル：${skipped}"
{
  echo "## PR の大きさ"
  echo "本体のコードの行数（追加＋削除）：**${total}** 行（警告の目安 ${limit} 行）。数えなかったテスト・生成物・ロックファイル：${skipped} 行"
  if [ -n "${rows}" ]; then
    echo
    echo "| 行数 | ファイル |"
    echo "|---|---|"
    # head ではなく awk にする。head が先に終わると sort が SIGPIPE で終わり、pipefail でエラーになるため
    sort -rn <<< "${rows%$'\n'}" | awk 'NR <= 10' | while IFS=$'\t' read -r lines path; do
      echo "| ${lines} | \`${path}\` |"
    done
  fi
} >> "${summary}"

if [ "${total}" -gt "${limit}" ]; then
  echo "::warning title=PR が大きい::本体のコードが ${total} 行（目安 ${limit} 行）。分けられないなら、PR の説明に理由を書く"
fi
