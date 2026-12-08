#!/usr/bin/env bash
# Claude Code の PostToolUse のフック（Edit・Write）。編集したファイルを、コミット前と同じ prek の設定で整形する。
# 整形の道具と対象は .pre-commit-config.yaml の1か所にし、ここには書かない（対象外のファイルは prek が Skipped にする）。
# 終了コード：0＝整形した・変更なし・対象外、2＝整形できない（構文の誤りなど。stderr を Claude に渡す）、1＝思いがけない失敗
set -Eeuo pipefail
shopt -s inherit_errexit
# フックでは終了コード2だけが特別。失敗したコマンドがたまたま2を返して紛れないよう、思いがけない失敗はいつも1にする
on_error() {
  local rc=$?
  # $(…) の中では元の終了コードのまま抜け、外で1回だけ知らせる
  ((BASH_SUBSHELL == 0)) || exit "${rc}"
  echo "format.sh: 思いがけない失敗（$1 行目、終了コード ${rc}）" >&2
  exit 1
}
trap 'on_error "${LINENO}"' ERR

file_path="$(jq -er '.tool_input.file_path')"
root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
case "${file_path}" in
  "${root}"/*) rel="${file_path#"${root}"/}" ;;
  # リポジトリの外（プランモードの計画のファイルなど）は対象外
  *) exit 0 ;;
esac
[[ -f "${file_path}" ]] || exit 0

cd "${root}"
format() {
  node_modules/.bin/prek run ruff-format prettier --files "${rel}"
}

# prek は、ファイルを書き換えただけでも失敗（files were modified）を返す。
# もう一度動かして通れば、書き換えただけと見なす。2回目も失敗なら整形できない
format > /dev/null 2>&1 && exit 0
if ! output="$(format 2>&1)"; then
  echo "${rel} を整形できなかった（prek の ruff-format・prettier）：" >&2
  echo "${output}" >&2
  exit 2
fi
