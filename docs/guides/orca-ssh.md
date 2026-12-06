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

## Orca で Claude Code を起動するときの注意（Bypass Permissions）

Orca は初期設定で、Claude Code を Bypass Permissions モード（`--dangerously-skip-permissions`）で起動しようとする。
次の準備がそろうまでは、Orca の Agent の設定から Bypass Permissions を外し、許可確認ありで起動する。

- 作業中の変更がコミットされている
- コンテナの中の git の名前とメールアドレスが設定されている（[環境構築](setup.md) の 4.2）
- `.claude/settings.json` の deny（`.env` の読み取り、`terraform apply` など）が、実際に止めることを確かめてある

## 作業ツリーの場所

- Orca は作業ツリーを `/home/vscode/orca/workspaces/<リポジトリ名>/<作業ツリー名>` に作る。作業中に一時的な作業ツリー（`.orca-preparing/...`）ができることもある
- 場所は Orca の Settings → General の「Workspace directory」で変えられる。「Apply to」で接続先のホストを選ぶと、そのホストだけの設定にできる。このリポジトリでは初期値のまま使う
- この Dev Container では `/home/vscode/orca` を名前付きボリュームにしているので、コンテナを作り直しても作業ツリーは残る
- ボリュームまで消して作り直したとき（[環境構築](setup.md) の「完全に作り直す」）は、作業ツリーの中身も消える。リポジトリの `.git` には作業ツリーの記録が残るので、`/workspaces/sans` で `git worktree prune` を実行して片付ける
- 作業ツリーには、コミットしていないファイル（`.private/` など）はコピーされない。依頼書と計画は `/workspaces/sans/.private/` を絶対パスで読む（`CLAUDE.md`）

## Orca のサーバーの識別情報

Orca は、つないだ先に Orca のサーバー（中継用のプログラム）を置く。サーバーの識別情報は `~/.orca/host-installation.json` にあり、これが変わると、Orca は「このホストでは別の Orca サーバーが実行されています」と表示し、サーバーの登録の解除とつなぎ直しが要る（つなぎ直すと、プロジェクトのパスを `/workspaces/sans` に指定し直す必要もある）。

- この Dev Container では、`~/.orca`（Orca の状態と識別情報）と `~/.orca-remote`（サーバーのプログラム）を名前付きボリュームにしているので、コンテナを作り直しても識別情報は変わらない
- ボリュームまで消して作り直したときは識別情報も消えるので、上のつなぎ直しが要る
- イメージを作り直したときは、ボリュームが残っていてもつなぎ直しが要る（次の節）

### イメージを作り直したとき

Dockerfile や Feature を変えると、イメージが作り直されて `/etc/machine-id`（マシンの識別情報）が変わる。Orca は machine-id からマシンを見分けるので、「別のマシンからつないだ」と判断し、`~/.orca` のボリュームを使わずに新しい場所でサーバーを起動する。
そのため、次の手順でつなぎ直す（#17）。

1. Orca が「このホストでは別の Orca サーバーが実行されています」と表示したら、サーバーの登録を解除してつなぎ直す
2. プロジェクトのパスが `/home/vscode` などに変わっているので、`/workspaces/sans` を指定し直す

ホスト鍵（ボリュームにある）は変わらないので、ホスト鍵の警告は出ない。
新しい場所のうち、Orca のデータ（`~/.orca-<8桁>`）はボリュームの外にある。そのため、machine-id が変わったあとは、イメージを変えずに作り直しても同じつなぎ直しが要る可能性がある（未確認、#16）。machine-id を作り直しても変わらないようにする対応は #17 で検討している

## つながらないとき

| 症状 | 確かめること |
|---|---|
| Windows から `127.0.0.1:2222` に届かない | PowerShell で `Test-NetConnection 127.0.0.1 -Port 2222`。WSL の中の Docker Engine を使っている場合は、WSL の localhost の転送が有効か（`.wslconfig` の `localhostForwarding`）を確かめる |
| 鍵で認証できない | `devcontainer exec --workspace-folder . cat /home/vscode/.ssh/authorized_keys` で公開鍵が登録されているか |
| 複数行のコマンドを貼り付けると「Paste cancelled: terminal focus changed before paste started」で止まる | 1行ずつ貼り付ける |
| SSH サーバーが動いていない | `devcontainer exec --workspace-folder . cat /tmp/sshd.log`。コンテナを起動し直すと `post-start.sh` が sshd を起動し直す |

## 検証の記録

Orca からの接続の検証の結果は #13 に残す。
