#!/usr/bin/env bash
# Claude Code の PreToolUse のフック（Edit・Write）。生成物とロックファイルの編集を止め、作り直し方を Claude に返す。
# 手で直しても、次に生成し直すと消え、CI の食い違いのチェックで落ちるため。
# 境界ではない（Bash からの書き込みは止めない。ADR-0010）。手で直す誤りに早く気づかせるためのもの。
# 状態ファイル（*.tfstate）は .claude/settings.json の Read の deny が Edit・Write も止めるので、ここには書かない。
# 終了コード：2＝止める（stderr を Claude に渡す）、0＝通す、1＝思いがけない失敗（入力を読めないなど。止めずに利用者に知らせる）
set -Eeuo pipefail
shopt -s inherit_errexit
# フックでは終了コード2だけが「止める」。失敗したコマンドがたまたま2を返して誤って止めないよう、思いがけない失敗はいつも1にする
# shellcheck disable=SC2329 # 下の trap から呼ぶ
on_error() {
  local rc=$?
  # $(…) の中では元の終了コードのまま抜け、外で1回だけ知らせる
  ((BASH_SUBSHELL == 0)) || exit "${rc}"
  echo "protect-files.sh: 思いがけない失敗（$1 行目、終了コード ${rc}）" >&2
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

block() {
  echo "${rel} は手で直さない。$1" >&2
  exit 2
}

case "${rel}" in
  packages/api-client/openapi.json | packages/api-client/src/client/*)
    block "生成物なので、リポジトリのルートで pnpm api-client:generate を動かして作り直す（.claude/rules/api-client.md）" ;;
  apps/web/src/routeTree.gen.ts)
    block "生成物なので、pnpm --filter @sans/web routes:generate で作り直す（.claude/rules/web.md）" ;;
  pnpm-lock.yaml)
    block "ロックファイルなので、pnpm add・pnpm remove・pnpm install で更新する" ;;
  uv.lock | */uv.lock)
    block "ロックファイルなので、uv add・uv remove・uv lock で更新する" ;;
  .terraform.lock.hcl | */.terraform.lock.hcl)
    block "ロックファイルなので、terraform init -upgrade で更新する" ;;
  .devcontainer/devcontainer-lock.json)
    block "ロックファイルなので、Dev Container の CLI（devcontainer upgrade）か Dependabot で更新する" ;;
  *) exit 0 ;;
esac
