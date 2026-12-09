# Orca から SSH でつなぐ

Orca は Dev Container を直接開けないため、Dev Container の中で SSH サーバーを動かし、Orca の SSH の接続先として登録する。
Orca は、つないだ先に中継用のプログラムを入れ、エージェント（Claude Code）・ターミナル・git をコンテナの中で動かす。エディタと差分の表示は PC 側に残る。

```mermaid
flowchart LR
  subgraph PC["PC（Windows または Mac）"]
    Orca["Orca"]
  end
  subgraph Container["Dev Container（dev）"]
    SSHD["SSH サーバー<br/>ポート 2222"]
    Claude["Claude Code・git・ターミナル"]
  end
  DB[("PostgreSQL（db）")]
  Orca -->|"127.0.0.1:2222<br/>専用の鍵で認証"| SSHD
  SSHD --> Claude
  Claude -->|"db:5432"| DB
```

## セキュリティの考え方

| 設定 | 理由 |
|---|---|
| ポートは `127.0.0.1:2222` にだけ公開する | LAN などほかの機器から届かないようにする |
| 鍵認証だけにする（パスワード認証は無効） | パスワードの総当たりを防ぐ |
| ログインできるのは `vscode` だけにし、root でのログインは禁止する | sshd の Feature は root のログインを許可する設定を書くため、`.devcontainer/sshd_config.d/sans.conf` で打ち消している |
| Orca 専用の鍵を作り、公開鍵だけをコンテナに登録する | ふだん使っている鍵をコンテナに渡さない。PC の `~/.ssh` はマウントしない（[ADR-0003](../adr/0003-use-dev-container.md)） |
| SSH エージェントの転送は無効にする | コンテナの中で許可確認を省略して動く Claude Code から、PC の鍵を使えないようにする |
| ホスト鍵は名前付きボリュームに置く | 作り直しても接続先の鍵が変わらないので、警告が出ない。警告を消すために確認を無効にする必要がない |

## 手順

### 1. Orca 専用の鍵を作る（初回だけ）

Orca を動かす PC で作る。鍵はプロジェクトごとに別に作り、名前は `<プロジェクト名>_devcontainer` にする（このリポジトリでは `sans_devcontainer`）。

**Windows（PowerShell）**
```powershell
ssh-keygen -t ed25519 -f $env:USERPROFILE\.ssh\sans_devcontainer -C sans-devcontainer
```

**Mac**
```bash
ssh-keygen -t ed25519 -f ~/.ssh/sans_devcontainer -C sans-devcontainer
```

### 2. 公開鍵をコンテナに登録する（初回だけ）

Dev Container を起動した状態で、リポジトリのフォルダで実行する。登録した鍵は名前付きボリュームに残る。

**Windows（WSL の中で実行。`<Windows のユーザー名>` は置き換える）**
```bash
devcontainer exec --workspace-folder . bash -c 'cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys' \
  < /mnt/c/Users/<Windows のユーザー名>/.ssh/sans_devcontainer.pub
```

**Mac**
```bash
devcontainer exec --workspace-folder . bash -c 'cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys' \
  < ~/.ssh/sans_devcontainer.pub
```

### 3. ホスト鍵の指紋を確かめて、ターミナルからつなぐ（初回だけ）

コンテナのホスト鍵の指紋を表示する。

```bash
devcontainer exec --workspace-folder . ssh-keygen -lf /etc/ssh/hostkeys/ssh_host_ed25519_key.pub
```

Orca を動かす PC のターミナルからつなぎ、表示された指紋が上と同じであることを確かめてから `yes` と答える。

```bash
ssh -i ~/.ssh/sans_devcontainer -p 2222 vscode@127.0.0.1    # Windows では -i $env:USERPROFILE\.ssh\sans_devcontainer
```

### 4. Orca に登録する

Orca の **Settings → SSH → Add Target** で次のように登録し、**Test** で確かめてから **Save** する。

| 項目 | 値 |
|---|---|
| Host | `127.0.0.1` |
| Port | `2222` |
| Username | `vscode` |
| Identity file | 手順1で作った秘密鍵（`sans_devcontainer`） |

最初の接続では、Orca が中継用のプログラムをコンテナに入れるため、時間がかかることがある。

## Orca で Claude Code を起動するときの権限の設定

Orca は初期設定で、Claude Code を許可確認を省略するモード（`--dangerously-skip-permissions`）で起動しようとする。
起動のモードは Settings → Agents の **Agent Permissions** で選ぶ（Manual・Auto・Yolo。Yolo が許可確認の省略）。どれを選ぶかは [ADR-0010](../adr/0010-claude-code-permissions.md) のモードの使い分けに従う。

どのモードでも、Claude Code は作業ツリー（またはリポジトリ）のいちばん上で始める。サブのフォルダ（`apps/api` など）で始めると、プロジェクトの設定（`.claude/settings.json`）の deny・ask・フックが読まれないため（確かめた範囲と残る危険は ADR-0010 の追記）。

| Agent Permissions | 使うとき |
|---|---|
| Auto | 既定 |
| Yolo | Dev Container の中でだけ使ってよい。`.claude/` の中のハーネスの設定を、ルールどおりの書き方（Edit・`sed -i`・`>` など）で書き換えるのを、許可確認の省略でも deny が止めることを確かめた。ただし、いちばん上で始めたときに限る。作業ツリー同士の書き換えを止めているのは、開発者のユーザーの設定だけ（#65）。確かめた範囲と残る危険は ADR-0010 の追記 |
| Manual | 1つずつ確かめながら進めたいとき |

Yolo で起動する前に、次もそろえる。

- 作業中の変更がコミットされ、push されている（作業のフォルダは PC 本体のフォルダと同じなので、コンテナの中で消すと PC 本体からも消える）
- コンテナの中の git の名前とメールアドレスが設定されている（[環境構築](setup.md) の 4.2）
- 作業ツリーのいちばん上で始める（上のとおり）
- 作業ツリー同士の書き換え（ある作業ツリーのセッションから、ほかの作業ツリーや `/workspaces/sans` のハーネスの設定を書き換えること）を止めているのは、開発者のユーザーの設定（`~/.claude/settings.json`）の絶対パスの deny だけ。ユーザーの設定はリポジトリに入らないので、この手当てのないコンテナでは止まらない（ADR-0010 の追記、#65）

設定は接続先のホストごとに持てる（Settings → Agents のエージェントごとの Command・Arguments は、ワークスペースを動かすホストの設定が使われる）。ただし Agent Permissions はアプリ全体の設定なので、ほかのホストやリポジトリにも効く。

## 作業ツリーの場所

- Orca は作業ツリーを `/home/vscode/orca/workspaces/<リポジトリ名>/<作業ツリー名>` に作る。作業中に一時的な作業ツリー（`.orca-preparing/...`）ができることもある
- 場所は Orca の Settings → General の「Workspace directory」で変えられる。「Apply to」で接続先のホストを選ぶと、そのホストだけの設定にできる。このリポジトリでは初期値のまま使う（変えると、開発者のユーザーの設定に作業ツリーの場所を絶対パスで書いた deny が外れる。ADR-0010 の追記）
- この Dev Container では `/home/vscode/orca` を名前付きボリュームにしているので、コンテナを作り直しても作業ツリーは残る
- ボリュームまで消して作り直したとき（[環境構築](setup.md) の「完全に作り直す」）は、作業ツリーの中身も消える。リポジトリの `.git` には作業ツリーの記録が残るので、`/workspaces/sans` で `git worktree prune` を実行して片付ける
- 作業ツリーには、コミットしていないファイル（`.private/` など）はコピーされない。依頼書と計画は `/workspaces/sans/.private/` を絶対パスで読む（`CLAUDE.md`）

## Orca のサーバーの識別情報

Orca は、つないだ先に Orca のサーバー（中継用のプログラム）を置く。サーバーの識別情報は `~/.orca/host-installation.json` にある。また、Orca は `/etc/machine-id`（マシンの識別情報）からマシンを見分ける。

この Dev Container では、次の3つを名前付きボリュームにしているので、コンテナやイメージを作り直しても識別情報は変わらず、つなぎ直しは要らない。

| ボリュームの中身 | 場所 |
|---|---|
| Orca の状態と識別情報 | `~/.orca` |
| サーバーのプログラム | `~/.orca-remote` |
| machine-id | `/var/lib/sans-machine-id`（`/etc/machine-id` はここへのリンク。`.devcontainer/features/machine-id` が張る） |

machine-id をボリュームに置く理由：machine-id はイメージに含まれるので、Dockerfile や Feature を変えてイメージを作り直すと変わる。変わると、Orca は「別のマシンからつないだ」と判断し、`~/.orca` を使わずにボリュームの外（`~/.orca-<8桁>`）で新しいサーバーを起動するため、つなぎ直しが要っていた（#17）。

リンクは SSH サーバーより先に張る。Orca は作り直した直後に自動でつなぎ直すので、イメージの machine-id のままつながると、Orca はそれを `~/.orca-remote/orcad-machine.json` にこのマシンとして記録し、以後はボリュームの外を使う。そのため、リンクは `post-start.sh` ではなく、ローカルの Feature（`.devcontainer/features/machine-id`）の entrypoint で張り、`overrideFeatureInstallOrder` で sshd の Feature より先に動かす。

### つなぎ直すとき

これらのボリュームを消して作り直したとき（[環境構築](setup.md) の「完全に作り直す」など）は、識別情報が変わるので、つなぎ直す。

1. Orca が「このホストでは別の Orca サーバーが実行されています」と表示したら、サーバーの登録を解除してつなぎ直す
2. プロジェクトのパスがホームのフォルダ（`/home/vscode`）などに変わっているので、`/workspaces/sans` を指定し直す

ホスト鍵は別のボリュームにあるので変わらず、ホスト鍵の警告は出ない。

## つながらないとき

| 症状 | 確かめること |
|---|---|
| Windows から `127.0.0.1:2222` に届かない | PowerShell で `Test-NetConnection 127.0.0.1 -Port 2222`。WSL の中の Docker Engine を使っている場合は、WSL の localhost の転送が有効か（`.wslconfig` の `localhostForwarding`）を確かめる |
| 鍵で認証できない | `devcontainer exec --workspace-folder . cat /home/vscode/.ssh/authorized_keys` で公開鍵が登録されているか |
| 複数行のコマンドを貼り付けると「Paste cancelled: terminal focus changed before paste started」で止まる | 1行ずつ貼り付ける |
| SSH サーバーが動いていない | `devcontainer exec --workspace-folder . cat /tmp/sshd.log`。コンテナを起動し直すと `post-start.sh` が sshd を起動し直す |

## 検証の記録

Orca からの接続の検証の結果は #13 に残す。
