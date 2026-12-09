#!/usr/bin/env bash
# Claude Code の Stop のフック。作業を終える前に、変更に応じて型チェックと関係する単体テストを動かす。
# 時機と時間の目安（30秒）は ADR-0011。テストのファイルだけが変わった領域では何も動かさない（ADR-0012）。
# 終了コード：2＝失敗（stderr を Claude に渡し、作業を続けさせる）、0＝通った・飛ばした・あきらめた・時間切れ。
# あきらめた・時間切れのときは、stdout の JSON（systemMessage）で利用者に知らせる。
#
# 変更の中身のハッシュで、同じ内容を何度も確かめない・止め続けないようにする。状態は
# `git rev-parse --git-path claude-stop-check` のディレクトリ（.git の中。作業ツリーごと、コミットされない）に置く。
#   passed：すべて通ったときのハッシュ。同じなら確かめずに終える
#   blocked：失敗して止めたときのハッシュ。止めた後（stop_hook_active）に同じなら、直せずにあきらめたと見なす
#   gave-up：あきらめたときのハッシュ。同じ内容のままなら、次の会話でも止めずに短く知らせる
set -Eeuo pipefail
shopt -s inherit_errexit
# フックでは終了コード2だけが「止める」。失敗したコマンドがたまたま2を返して作業の終わりを止め続けないよう、
# 思いがけない失敗はいつも1にする（止めずに利用者に知らせる）
on_error() {
  local rc=$?
  # $(…) の中では元の終了コードのまま抜け、外で1回だけ知らせる
  ((BASH_SUBSHELL == 0)) || exit "${rc}"
  echo "stop-check.sh: 思いがけない失敗（$1 行目、終了コード ${rc}）" >&2
  exit 1
}
trap 'on_error "${LINENO}"' ERR

# 予算はスクリプトの始めから数える（ハッシュを作る時間も含める）
budget="${SANS_STOP_CHECK_BUDGET:-30}"
deadline=$((SECONDS + budget))
stop_hook_active="$(jq -r '.stop_hook_active // false')"
root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
cd "${root}"

notify() {
  jq -n --arg m "$1" '{systemMessage: $m}'
  exit 0
}

# 変更したファイル（作業中の変更と、追跡していないファイル）。消したファイルは渡さない。
# 先に変数に入れる。プロセス置換（< <(git …)）では、git が失敗しても止まらず、変更なしとして通ってしまうため。
# core.quotePath=false：付けないと、日本語などのファイル名が "\343…" の形で出て、ファイルとして見つからない
tracked_changed="$(git -c core.quotePath=false diff --name-only HEAD)"
untracked="$(git -c core.quotePath=false ls-files --others --exclude-standard)"
all_changed="$(printf '%s\n%s\n' "${tracked_changed}" "${untracked}" | sort -u)"
changed=()
while IFS= read -r f; do
  [[ -n "${f}" && -e "${f}" ]] && changed+=("${f}")
done <<< "${all_changed}"

# テストのファイルのパターンの正本はここ。.github/scripts/check-pr-size.sh の除外も、これに合わせる
api_test_re='^apps/api/tests/'
web_test_re='(\.test\.tsx?$|^apps/web/src/(test|mocks)/)'
e2e_test_re='\.spec\.ts$'

api_src=() api_tests=() conftest=false api_deps=false
web_src=() web_tests=() api_client=false
# e2e のうち、テストのファイルでないもの（補助のファイル、Playwright の設定）が変わったか
e2e_non_test=false
for f in "${changed[@]}"; do
  case "${f}" in
    apps/api/tests/conftest.py) conftest=true ;;
    apps/api/pyproject.toml | apps/api/uv.lock) api_deps=true ;;
  esac
  if [[ "${f}" =~ ^apps/api/.*\.py$ ]]; then
    if [[ "${f}" =~ ${api_test_re} ]]; then api_tests+=("${f}"); else api_src+=("${f}"); fi
  elif [[ "${f}" =~ ^(apps/web|packages)/.*\.tsx?$ ]]; then
    if [[ "${f}" =~ ${web_test_re} ]]; then
      web_tests+=("${f}")
    else
      web_src+=("${f}")
      [[ "${f}" == packages/api-client/* ]] && api_client=true
    fi
  elif [[ "${f}" =~ ^(e2e/.*\.ts|playwright\.config\.ts)$ ]]; then
    [[ "${f}" =~ ${e2e_test_re} ]] || e2e_non_test=true
  fi
done

# 型チェックとテストは、領域（api・web・e2e）ごとに、テストのファイルでないもの（ソース、依存、設定、
# E2E の補助）が変わったときだけ動かす。テストのファイルだけが変わった領域（テストを先に書いた直後）では、
# まだない関数の import による型の誤りと、テストの失敗が正しい状態のため。止めると、開発者が結果を見る前に
# 実装が始まってしまう。その領域の実装を始めれば、そのときに動く（ADR-0012）
has_api=false has_web=false
if ((${#api_src[@]} > 0)) || [[ "${api_deps}" == true ]]; then
  has_api=true
fi
if ((${#web_src[@]} > 0)); then
  has_web=true
fi
# 動かすものがない（文書だけの変更、テストのファイルだけの変更など）
[[ "${has_api}" == true || "${has_web}" == true || "${e2e_non_test}" == true ]] || exit 0

state="$(git rev-parse --git-path claude-stop-check)"
mkdir -p "${state}"
# 追跡していないファイルは名前と中身。リンクは中身をたどらず、リンク先の名前で数える。
# 中身のハッシュは先に変数に入れる（printf の引数の中の $(…) が失敗しても、set -e では止まらないため）
untracked_sig=""
while IFS= read -r f; do
  if [[ -L "${f}" ]]; then
    target="$(readlink "${f}")"
    untracked_sig+="link ${f} -> ${target}"$'\n'
  elif [[ -f "${f}" ]]; then
    object="$(git hash-object -- "${f}")"
    untracked_sig+="file ${f} ${object}"$'\n'
  fi
done <<< "${untracked}"
hash="$(
  {
    git rev-parse HEAD
    git diff HEAD --binary
    printf '%s' "${untracked_sig}"
  } | sha256sum | cut -d' ' -f1
)"
read_state() { cat "${state}/$1" 2>/dev/null || true; }
write_state() {
  printf '%s\n' "${hash}" > "${state}/$1.tmp"
  mv "${state}/$1.tmp" "${state}/$1"
}

[[ "${hash}" == "$(read_state passed)" ]] && exit 0
if [[ "${hash}" == "$(read_state gave-up)" ]]; then
  notify "作業の終わりのチェック：前回確かめきれなかった変更のまま終えた（記録：${state}/last.log）"
fi
if [[ "${stop_hook_active}" == true && "${hash}" == "$(read_state blocked)" ]]; then
  write_state gave-up
  notify "作業の終わりのチェック：失敗が直らないまま終えた。確かめてほしい（記録：${state}/last.log）"
fi

log="${state}/last.log"
: > "${log}"
failures=() timed_out=()

# 使い方：check <名前> <コマンド…>。残りの予算で動かし、所要時間を記録に書く
check() {
  local name="$1" out rc start remaining
  shift
  remaining=$((deadline - SECONDS))
  if ((remaining <= 0)); then
    timed_out+=("${name}")
    return
  fi
  out="$(mktemp)"
  start="$(date +%s%N)"
  rc=0
  timeout "${remaining}" "$@" > "${out}" 2>&1 || rc=$?
  {
    echo "=== ${name}（$(( ($(date +%s%N) - start) / 1000000 )) ms、終了コード ${rc}）"
    cat "${out}"
  } >> "${log}"
  if ((rc == 124)); then
    timed_out+=("${name}")
  elif ((rc != 0)); then
    failures+=("${name}")
    {
      echo "--- ${name}"
      tail -n 50 "${out}"
    } >> "${state}/failures.tmp"
  fi
  rm -f "${out}"
}
rm -f "${state}/failures.tmp"

# 関係する api のテスト。api のソースか依存が変わったときだけ動かす（上と同じ理由）。
# そのとき、依存か conftest.py も変わっていれば、すべてのテストを動かす
api_test_targets=()
if [[ "${has_api}" == true && ("${api_deps}" == true || "${conftest}" == true) ]]; then
  api_test_targets=(tests)
elif [[ "${has_api}" == true ]]; then
  for f in "${api_src[@]}"; do
    rel="${f#apps/api/}"
    case "${rel}" in
      app/features/*/*)
        name="${rel#app/features/}"
        candidate="tests/features/${name%%/*}"
        ;;
      app/*)
        dir="$(dirname "${rel#app/}")"
        base="$(basename "${rel}")"
        if [[ "${dir}" == . ]]; then candidate="tests/test_${base}"; else candidate="tests/${dir}/test_${base}"; fi
        ;;
      *) candidate="" ;;
    esac
    [[ -n "${candidate}" && -e "apps/api/${candidate}" ]] && api_test_targets+=("${candidate}")
  done
  for f in "${api_tests[@]}"; do api_test_targets+=("${f#apps/api/}"); done
fi

if [[ "${has_api}" == true ]]; then
  check "ty" uv run --directory apps/api --locked ty check
  if ((${#api_test_targets[@]} > 0)); then
    sorted_targets="$(printf '%s\n' "${api_test_targets[@]}" | sort -u)"
    mapfile -t api_test_targets <<< "${sorted_targets}"
    check "pytest" uv run --directory apps/api --locked pytest -q -x -p no:cacheprovider "${api_test_targets[@]}"
  fi
fi
if [[ "${has_web}" == true ]]; then
  check "web の型チェック" pnpm --filter @sans/web typecheck
  [[ "${api_client}" == true ]] && check "api-client の型チェック" pnpm --filter @sans/api-client typecheck
  web_targets=()
  for f in "${web_src[@]}" "${web_tests[@]}"; do web_targets+=("../../${f}"); done
  check "vitest" pnpm --filter @sans/web exec vitest related --run --passWithNoTests "${web_targets[@]}"
fi
[[ "${e2e_non_test}" == true ]] && check "e2e の型チェック" pnpm typecheck:e2e

if ((${#failures[@]} > 0)); then
  write_state blocked
  {
    echo "作業の終わりのチェックで失敗した（${failures[*]}）。直してから終える。"
    cat "${state}/failures.tmp"
  } >&2
  rm -f "${state}/failures.tmp"
  exit 2
fi
if ((${#timed_out[@]} > 0)); then
  notify "作業の終わりのチェック：${budget}秒で確かめきれなかった（${timed_out[*]}）。コミット前のチェックと CI で確かめる（記録：${log}）"
fi
write_state passed
rm -f "${state}/blocked" "${state}/gave-up"
