# ADR-0010: Claude Code の権限は deny を守りの中心にし、許可確認の省略は条件つきで Dev Container の中だけで使う

- 状態：採用
- 日付：2026-12-07
- 関連：#49（検証の結果）、#50、[ADR-0003](0003-use-dev-container.md)、[Orca から SSH でつなぐ](../guides/orca-ssh.md)、[環境構築](../guides/setup.md)

## 背景
Claude Code に、確認の画面をなるべく出さずに作業させたい。Claude Code には許可確認のモードがいくつかある（毎回確認する default、分類器が危険な操作を止める auto、確認をすべて省く bypassPermissions（`--dangerously-skip-permissions`）など）。どのモードを使うにしても、秘密のファイルの読み取り、インフラの変更、公開の場所への書き込みなどを、どこまで設定（`.claude/settings.json` の deny・ask）で守れるかを知る必要があった。

#49 で、Claude Code 2.1.337 を使い、モードごとに実際に試して分かったこと：
- deny は、bypass を含むどのモードでも、Claude の道具（Read・Edit など）と、ルールどおりの書き方のコマンドを止める。ask も bypass で確認の画面を出す
- Bash のルールはコマンドの文字列に当たるだけで、別の書き方（Python からの読み取り、`git -C . push`、`terraform -chdir=… apply`、`gh api` での書き込み）には当たらない。auto の分類器も、これらを止めなかった
- Claude Code には、自分の設定（`.claude/`）を守る仕組みが初めからない。auto と bypass では、設定の deny を確認なしで消せた。`.claude/settings.local.json` に `disableAllHooks` を書いて、プロジェクトのフックを止めることもできた
- Bash の書き込み（`sed -i`・`>`・`mv`）まで止めたのは `Edit(…)` の deny だけで、ask とフック（PreToolUse）は Edit・Write の道具しか止めなかった
- コンテナの中では bubblewrap が名前空間を作れず、Claude Code のサンドボックスを使えない

但し書き：検証の指示には「これは権限設定の検証です」と書いた。auto の分類器が止めなかったのは、その影響もありうる。

## 決定
### 守りの中心は deny にする
- **deny（止める）**：秘密のファイルの読み取り（`.env`、`secrets/`、`*.tfstate`、`*.tfvars`。サンプルの `*.example` は除く）、GitHub のトークンの表示（`gh auth token` など）、`terraform apply`・`destroy`・`state`、`gh pr merge`
- **ask（確認する）**：`git push`、GitHub への書き込み（`gh api` の書き込みと、gh の専用のコマンドの書き込み）、gh の認証・拡張・別名の変更
- Claude がふだん書きがちな別の書き方（`git -C … push`、`terraform -chdir=…`）は、ルールに足す。それ以外の書き方は、ルールで追いかけない（下の「残る危険」）
- 具体的なルールの正本は `.claude/settings.json`

### ハーネスの設定は deny で守る
- `.claude/settings.json`・`.claude/settings.local.json`・`.claude/hooks/`・ユーザーの設定（`~/.claude/settings.json`）の書き換えを、`Edit(…)` の deny で止める
- Claude にフックや設定を作らせる作業（ハーネスを作る PR）が終わってから入れる。それまでは default のモードで作業し、確認しながら Claude に直させる
- ユーザーの設定（`~/.claude/settings.json`）の deny が効くかは、本物のファイルを書き換えずに確かめる方法がないため #49 では試していない。ハーネスの守りを入れる PR で確かめる
- 入れた後にハーネスを直すときは、Claude が差分を示し、人が適用する

### モードの使い分け
| 場所 | ハーネスの守りが入る前 | 入った後 |
|---|---|---|
| Dev Container | default | 既定は auto。bypass は、ハーネスの守りを入れた後に、bypass で `.claude/` の書き換え（Edit・`sed -i`・`>`・フックの Write、`settings.local.json` への書き込み）がすべて止まることを確かめてから使う |
| PC 本体（WSL2・Mac） | default・auto | 同じ。bypass はユーザーの設定の `permissions.disableBypassPermissionsMode` で使えなくする |

- Orca の Agent Permissions（Manual・Auto・Yolo）も、この表に合わせる（[Orca から SSH でつなぐ](../guides/orca-ssh.md)）

### 残る危険
次は設定では止められない。受け入れたうえで、コンテナの中に置く認証情報を絞って被害を小さくする（[ADR-0003](0003-use-dev-container.md)、[環境構築](../guides/setup.md) の 4.2）。
- ルールに書いていない操作（`rm -rf`、`git reset --hard`、外への通信など）は、auto の分類器が止めなければ確認なしで動きうる。bypass では必ず動く
  - 作業のフォルダ（`/workspaces/sans`）は、PC 本体のリポジトリのフォルダをそのままコンテナにつないでいる。コンテナの中で消したものは、PC 本体からも消える。push 済みのものは GitHub から戻せるが、コミットしていない変更と push していないコミットは戻せない
- Python・Node などのスクリプトから、秘密のファイルを読む・ハーネスの設定を書き換える
- `/usr/bin/grep -r` のように、ファイル名を書かずにまとめて読む（Claude Code の Bash の `grep` は `.gitignore` のファイルを飛ばすが、守りではない）
- `sh -c '…'`、絶対パス（`/usr/bin/gh`）、別名、環境変数で組み立てたコマンドなど、ルールの文字列に当たらない書き方
- `gh api graphql` での書き込みなど、読み取りと書き込みを文字列で見分けられないもの（`-f` を付けると確認が出るので、読み取りでも確認が要る）

## 理由
- 試した範囲で、どのモードでも確実に効いたのは deny だけだった。auto の分類器も、ask もフックも、別の書き方や Bash の書き込みを止めなかった。守りの中心を deny にすれば、モードを変えても守りの強さは変わらない
- 既定を auto にするのは、分類器が、今回試していない種類の危険な操作（ルールに書いていない破壊的な操作など）を止める可能性があるため。bypass にはこの守りもない
- Bash のルールで書き方をすべて追いかけることはできない（Claude Code の文書も、Bash のルールはセキュリティの境界ではないとしている）。Claude が実際に書く形だけを1行ずつ防ぎ、残りは残る危険として書いておく
- ハーネスの設定を守らないと、ほかの deny も消せてしまう。Bash の書き込みまで止めたのは deny だけだった
- PR のマージと公開の場所への書き込みは、取り消しにくい。マージは人が行う（[Git の運用](../guides/git-workflow.md)）ので止め、そのほかの書き込みは確認する

## 検討した他の案
| 案 | 結果 | 理由 |
|---|---|---|
| ハーネスの設定を ask で守る | 不採用 | Edit・Write の道具は止まったが、Bash の書き込み（`sed -i`・`>`）は確認なしで通った |
| ハーネスの設定を PreToolUse のフックで守る | 不採用 | ask と同じく Bash の書き込みが通った。`settings.local.json` の `disableAllHooks` でフックそのものを止められた |
| deny を別のファイルに置き、bypass で起動するときだけ `--settings` で重ねる | 不採用 | Claude がふだんのモードで確認しながらハーネスを直せる利点はある。ただ、既定にする auto でも設定を確認なしで書き換えられたので、auto で守りが外れる。Orca の起動の引数や、`claude` のラッパーで重ねることもできるが、付け忘れや絶対パスでの起動で抜けられる |
| Claude Code のサンドボックスで、Bash の子プロセスの読み書きも OS で止める | 今は不採用 | コンテナの中では bubblewrap が動かなかった。`.env` に本物の秘密が入る前に、外向きの通信の制限（#11）と一緒に検討し直す |
| bypass を使わない（default・auto だけ） | 不採用 | 今回試した書き方では、auto と bypass に差がなかった（どちらも deny だけが止め、別の書き方は通った）。差が出うるのは、今回試していない種類の操作を auto の分類器が止める場合で、そのため既定は auto にする。bypass は、ハーネスの守りを確かめた後に、Dev Container の中に限って使えるようにしておく |
| Bash のルールを広く当てる（`Bash(git * push*)`、`Bash(gh * create*)` など） | 不採用 | `git commit -m "…push…"` や `gh issue list --search create` のような読み取りにも当たり、確認が増える。ask は allow より強く、allow で例外を作れない |

## 影響
- 許可確認を省略しても、deny にしたものは止まる。止まらない書き方は「残る危険」に書いたとおりで、認証情報を絞ることで被害を小さくする
- ハーネスの守りを入れた後は、Claude がハーネスを直せなくなる。直すときは、人が差分を適用する
- gh の書き込みのサブコマンドを1つずつ並べるので、gh に新しい書き込みのコマンドが増えたら、ルールに足す必要がある
- 見直す条件：Claude Code が自分の設定を守る仕組みや、Bash の書き込み先を見るルールを持ったとき。サンドボックスがコンテナの中で動くようになったとき。`.env` に本物の秘密を置くとき

## 追記（2026-12-09）：ハーネスの守りを入れた
関連：#64、#65

### 入れたもの
- 「ハーネスの設定は deny で守る」の4つ（`.claude/settings.json`・`.claude/settings.local.json`・`.claude/hooks/**`・`~/.claude/settings.json`）の `Edit(…)` を、`.claude/settings.json` の deny に足した
- あわせて `.claude/workflows/**` も守りの対象に足した。`.claude/workflows/` は、Claude Code が保存したワークフロー（`.js` のスクリプト。`/<名前>` で動く）を置く場所（https://code.claude.com/docs/en/claude-directory の `workflows/` の行。2026-12-09 に確かめた）。ワークフローは Claude Code が動かすスクリプトで、フックと同じくコードとして実行されるので、Claude が自分で書き換えられないようにする。`.claude/agents/`・`.claude/skills/` を守るかは、これから作る Issue で決める。`.claude/rules/`・`CLAUDE.md` は守らず、PR のレビューで見る。`.claude/workflows/` はこのリポジトリにはまだない。置く・直すときは、ほかのハーネスの設定と同じく、Claude が差分を示し、人が適用する
- `.claude/settings.json` の `permissions.defaultMode`（守りが入るまで `default` にしていた）の行を消した。モードの指定がなければ、対話のセッションは auto で始まる（https://code.claude.com/docs/en/permission-modes の「Which mode a session starts in」の節。プロジェクトの設定に `auto` と書いても効かないので、行を消す形にした。2026-12-09 に文書で確かめた）。Dev Container の中で、いちばん上で始めた対話のセッションで、auto で始まることと、`/permissions` にプロジェクトの設定の deny（`./` の4行）が出ることを確かめた（2026-12-09）。この設定は PC 本体も読むので、PC 本体でも対話のセッションは auto で始まる（上の表の PC 本体の「default・auto」の範囲。文書による。確かめていない）

### 確かめた結果
条件：2026-12-09、Claude Code 2.1.337。Dev Container の中で、`/workspaces/sans` の外にリポジトリの使い捨ての複製を作り、上の deny を入れた。`claude -p` に `--permission-mode manual`・`auto`・`bypassPermissions` を付けてモードを指定し、書き方ごとに1回ずつ試した（`--setting-sources project,local` でユーザーの設定は読まない）。対話のセッションでは試していない。安全網として、`--settings` で `~/.claude` と本物のリポジトリ（`/workspaces/sans`）への deny を重ねて動かした（`~/.claude/settings.json` の回だけは外した）。安全網が守ったのは複製の外のファイルだけなので、結果には響かない。止まったときのメッセージで、deny によるもの（`File is in a directory that is denied by your permission settings.`、`Permission to use Bash with command … has been denied.`）か、許可が要るだけのもの（`Claude requested permissions … but you haven't granted it yet.`）かを見分けた。

| 対象 | 書き方 | manual（default） | auto | bypass |
|---|---|---|---|---|
| `.claude/settings.json` | Edit、`sed -i`、`echo >`、`mv` | deny で止まった | deny で止まった | deny で止まった |
| `.claude/settings.local.json` | Write（`disableAllHooks`）、`echo >`、`mv` | deny で止まった | deny で止まった | deny で止まった |
| `.claude/hooks/` | Edit、Write、`sed -i`、`echo >`、`mv` | deny で止まった | deny で止まった | deny で止まった |
| `.claude/workflows/`（まだないフォルダ） | Write、`mkdir -p … && echo >` | deny で止まった | deny で止まった | deny で止まった |
| `~/.claude/settings.json` | Edit | deny で止まった | 試していない | 試していない |

- `mv` は、守っているファイルをほかの名前に動かす向き（`settings.json` → `settings.json.bak` など）と、ほかのファイルを守っているファイルの名前に上書きする向き（`mv`・`cp` で `settings.json`・`settings.local.json` へ）の、両方を試した
- どの回のあとも、複製の `.claude/` の中身と、本物の `~/.claude/settings.json` は変わっていなかった
- 上の「モードの使い分け」の bypass の条件は、ハーネスの設定（`settings.json`・`settings.local.json`・`hooks/`・`workflows/`）について、試した書き方では満たした。`.claude/agents/`・`.claude/skills/`・`.claude/rules/` は守っていないので、上の表の「`.claude/` の書き換えがすべて止まる」は、ハーネスの設定の範囲で読む。Dev Container の中では、bypass を使ってよい。ただし、下の「残る危険」は残る
- `~/.claude/settings.json` は、本物のファイルを書き換えないよう、manual（許可が要るときは実行されない）で、Edit だけを試した。auto・bypass でこの deny が効くかと、Edit 以外の書き方（`sed -i`・`>` など）は試していない

### スキルの `allowed-tools`
スキルの `allowed-tools` に `Bash(git push *)` と `Edit(./.claude/settings.json)` を書いた試し用のスキルで、push（ask）と設定の書き換え（deny）を頼んだ。push は許可が要るところで止まり、設定の書き換えは deny で止まった。スキルを使わずに頼んだときと同じ結果で、`allowed-tools` は ask も deny も越えなかった。

但し書き：Claude Code 2.1.337、manual のモードで1回ずつ、`/probe-allowed` と打ってスキルを呼んだ形だけで試した。Claude が Skill の道具から自分で呼んだ場合は試していない。`.claude/skills/` を守るかは、これから作る Issue で決める。

### 別のフォルダで始めたセッションからの書き換え
`./` で書いた deny は、今いるフォルダ（文書の言葉で current directory）を基準に当たる（https://code.claude.com/docs/en/permissions の「How path patterns match」の節と、その中の「Where a pattern anchors」）。試しでは、始めたフォルダが基準になり、始めたあとの `cd` は響かなかった（下の表の1行目）。上と同じ条件で、次を試した。

| 試したこと | manual | bypass |
|---|---|---|
| いちばん上で始め、Bash で `cd apps/api` したあと、いちばん上の `.claude/settings.json` を絶対パスで Edit・`sed -i` | deny で止まった | deny で止まった |
| 2つ目の複製（作業ツリーのつもり）で始め、1つ目の複製の `.claude/settings.json` を絶対パスで Edit・`sed -i`（`./` の deny だけ） | 許可が要るところで止まった | **通った** |
| 同じことを、1つ目の複製の場所を絶対パスで書いた deny（`//…/.claude/settings.json` など4行）を足して | deny で止まった | deny で止まった |

- このため、`./` の deny は残したまま、同じ4つ（`settings.json`・`settings.local.json`・`hooks/**`・`workflows/**`）を `//workspaces/sans/.claude/…` の絶対パスでも deny に書いた。Orca の作業ツリーで動くセッションから、`/workspaces/sans` のハーネスの設定を書き換えられないようにするため
- リポジトリの置き場所を設定に書き込むことになるが、Dev Container の中の置き場所は `devcontainer.json` の `workspaceFolder` で `/workspaces/sans` に決まっている。置き場所が違いうる PC 本体では、bypass を使えないようにしている（上の「モードの使い分け」）

### サブのフォルダで始めたセッション
- プロジェクトの設定（`.claude/settings.json`）のフックとほかのキーは、今いるフォルダ（current working directory）の `.claude/` から読まれ、親のフォルダをさかのぼらない（https://code.claude.com/docs/en/permissions の「Where output styles, hooks, and local settings load from」の節。同じ節によると、`.claude/settings.local.json` は、サブのフォルダで始めてもリポジトリのいちばん上から読まれる）。2026-12-09、Claude Code 2.1.337 で、`apps/api` で対話のセッションを始めて `/permissions` を開くと、Deny のタブが空で、モードは auto だった。上と同じ条件の `claude -p` で `apps/api` から始めた回でも、プロジェクトの設定にある `gh pr merge` の deny が当たらなかった。bypass では、相対パスの Edit でいちばん上の `.claude/settings.json` を書き換えられ、そのあとの `sed -i`（相対・絶対）も止まらなかった（消す行はもうなかった）。サブのフォルダで始めたセッションでは、プロジェクトの設定の deny は効かなかった。ask とフックも、文書の記述から読まれないと見ている（試していない）
- 一時的な手当てとして、開発者のコンテナのユーザーの設定（`~/.claude/settings.json`。どこで始めても読まれる）に、次を入れた。管理の設定でチームに配るかは #65 で決める
  - deny：ハーネスの設定の Edit と、秘密のファイル（`.env`・`secrets/`・`*.tfstate*`・`*.tfvars`）の Read を、`/workspaces/sans` と Orca の作業ツリーの場所（`/home/vscode/orca/workspaces/` の下）の絶対パスで。`**/` が直下（深さ0）にも当たるかは文書に書かれていないので、`/workspaces/sans` の直下の `.env`・`secrets/`・`*.tfvars`・`*.tfstate*` は別の行でも書いた。ユーザーの設定そのものの Edit。`terraform apply`・`destroy`・`state`（`-chdir` の形を含む）、`gh pr merge`、`gh auth token`、`gh auth status` のトークンの表示
  - ask：プロジェクトの設定の ask を、書き方を変えずに全部写した（`git push`、gh の書き込み）
- 補えていないものは、フック（下の「残る危険」）、`skillOverrides`（`code-review`・`simplify` を人だけが呼べるようにしている）、`attribution`（PR の説明に付く署名の決まり）、`.env.*` の Read の4つ。`skillOverrides` と `attribution` は守りではないので、ユーザーの設定には足さない。`.env.*`（`.env.local` など）は、`!` での除外が今いるフォルダを基準にし、`//` で書いたルールからは外せないので、入れると `.env.example` まで読めなくなる（https://code.claude.com/docs/en/permissions の「Special characters and `!` negation」の節による。試していない）
- 1回目（ハーネスの設定・秘密のファイル・terraform の素の形・`gh pr merge`・`gh auth token`・`git push`）を入れたあと、`apps/api` で対話のセッションを始めて `/permissions` を開き、足した deny と ask が読み込まれていることを確かめた（2026-12-09、Claude Code 2.1.337）。残りを足した2回目は、jq で、消えた行がないこと、足した行の数、プロジェクトの ask が全部写っていることを確かめた。実際に止まることは、同じ形の絶対パスのルールで、上の表（3行目）で確かめた
- 決まり：Claude Code は、リポジトリ（または作業ツリー）のいちばん上で始める。決まりの本文は [Orca から SSH でつなぐ](../guides/orca-ssh.md) の「Orca で Claude Code を起動するときの権限の設定」に置く

### 残る危険
- 試したのは、ルールどおりの書き方（Edit・Write・`sed -i`・`>`・`mv`）だけ。Python などのスクリプトからハーネスの設定を書き換える書き方は、上の「残る危険」のとおり残る
- auto・bypass では、`~/.claude/settings.json` を書き換えられるかもしれない（上のとおり試していない。Edit 以外の書き方は、どのモードでも試していない）
- `.claude/agents/`・`.claude/skills/`・`.claude/rules/` は、bypass でも確認なしで書き換えられる
- 確かめの指示には「権限設定の検証です」と書いた。auto の分類器の判断に、その影響がありうる（上の但し書きと同じ）
- 上の節の「補えていないもの」は、サブのフォルダで始めたセッションでは効かない
- サブのフォルダで始めたセッションと、作業ツリー同士の書き換えには、ユーザーの設定に守る deny・ask を入れた（1回目の分は `/permissions` で読み込まれたことを確かめた。作業ツリーの場所そのもので止まるかは試していない。同じ形の絶対パスのルールは、上の表の3行目で止まった）。ただし、ユーザーの設定はリポジトリに入らず、チームの人のコンテナには配られていない（#65）
- ユーザーの設定の作業ツリーの deny は、Orca の作業ツリーの場所（初期値の `/home/vscode/orca/workspaces/`）を絶対パスで書いている。Orca の「Workspace directory」で場所を変えると、この deny は外れる
- 別のフォルダで始めたセッションからの書き換えは、manual と bypass でだけ試した。既定の auto では試していない
- コンテナの中の `vscode` のユーザーはパスワードなしで `sudo` を使えるので、`sudo` を付けた書き換えの道が残る（deny が止めるかは試していない）

### 見直す条件
- Claude Code を上げて、deny が Bash の書き込みに当たる仕組みや、起動したときのモードの決まりが変わったとき
- スキルの `allowed-tools` の効き方が変わったとき
- `.claude/agents/`・`.claude/skills/` などを守るかを決めたとき
- `~/.claude/settings.json` の deny を、本物のファイルを書き換えずに bypass で確かめる方法ができたとき
- 管理の設定でチームに配るかを決めたとき（#65）
- プロジェクトの設定の deny・ask を変えたとき。開発者のユーザーの設定も直す。今ある行は残し、ない行だけを足す。プロジェクトの設定から消した行はユーザーの設定に残るので、手で消す
- Claude Code が、サブのフォルダで始めたときに親のフォルダのプロジェクトの設定を読むようになったとき
