# 環境構築

開発は Dev Container の中で行う（[ADR-0003](../adr/0003-use-dev-container.md)）。起動は devcontainer CLI で行い、エディタは Orca を SSH でつなぐ。VS Code を使う場合の手順は最後にある。

## 必要なもの

| 必要なもの | Windows | Mac |
|---|---|---|
| WSL2 | 必要。リポジトリは WSL の中（Linux 側のフォルダ）に置く | — |
| Docker | Docker Desktop（WSL の連携を有効にする）か、WSL の中の Docker Engine | Docker Desktop など |
| git | WSL の中に入れる | Xcode Command Line Tools など |
| devcontainer CLI | 下の手順で WSL の中に入れる | 下の手順で入れる |

Windows では、リポジトリを `/mnt/c` の下（Windows 側のフォルダ）に置かない。ファイルの読み書きが遅くなるため。

### PC 本体でも Claude Code を使う場合

許可確認を省略するモード（`--dangerously-skip-permissions`）は、Dev Container の中でだけ使う（[ADR-0003](../adr/0003-use-dev-container.md)、[ADR-0010](../adr/0010-claude-code-permissions.md)）。PC 本体（WSL2・Mac）では使えないように、PC 本体のユーザーの設定（`~/.claude/settings.json`）の `permissions` に `"disableBypassPermissionsMode": "disable"` を足す。

ファイルがないときは、次の内容で作る。

```json
{
  "permissions": {
    "disableBypassPermissionsMode": "disable"
  }
}
```

ファイルがすでにあるときは、上の内容で上書きしない（ほかの設定が消える）。今の設定を残したまま1項目だけ足すには、PC 本体で次を実行する。`jq` がなければ先に入れる（WSL は `sudo apt install jq`、Mac は `brew install jq`）。`permissions` がなければ作られる。

```bash
cp ~/.claude/settings.json ~/.claude/settings.json.bak
jq '.permissions.disableBypassPermissionsMode = "disable"' ~/.claude/settings.json > ~/.claude/settings.json.tmp \
  && mv ~/.claude/settings.json.tmp ~/.claude/settings.json
```

`jq` が失敗したとき（今の設定に書き間違いがある、など）は、`settings.json` は変わらない。`settings.json.tmp` が残っていれば消す。

エディタで直す場合は、`permissions` の中（なければ一番外の `{ }` の中に `"permissions": { }` を作る）に `"disableBypassPermissionsMode": "disable"` を足す。

足したあとに `claude --dangerously-skip-permissions` で起動すると、許可確認を省略しないモードで開く。この設定は PC 本体のユーザーの設定にだけ書き、リポジトリの `.claude/settings.json` には書かない（Dev Container の中でも同じファイルを読むため）。

## 1. devcontainer CLI を入れる

公式のスクリプトで入れる。**Node.js を先に入れる必要はない**（スクリプトが CLI 専用の Node.js を一緒に入れる）。WSL と Mac で同じ手順。

```bash
curl -fsSL https://raw.githubusercontent.com/devcontainers/cli/main/scripts/install.sh | sh
echo 'export PATH="$HOME/.devcontainers/bin:$PATH"' >> ~/.bashrc   # zsh なら ~/.zshrc
source ~/.bashrc
devcontainer --version
```

- 入る場所は `~/.devcontainers`。更新は `sh -s -- --update`、削除は `sh -s -- --uninstall` を付けて同じスクリプトを実行する
- npm で入れる方法（`npm install -g @devcontainers/cli`）もあるが、Node.js 22.12 以降と、依存パッケージのビルド用の Python・C/C++ が要るため、ここではスクリプトを使う

## 2. リポジトリを clone する

```bash
mkdir -p ~/projects && cd ~/projects
git clone https://github.com/Yogiashi/sans.git
cd sans
```

## 3. Dev Container を起動する

```bash
devcontainer up --workspace-folder .
```

- 初回はイメージのビルドとツールのインストールで数分かかる
- 開発用コンテナ（`dev`）と PostgreSQL（`db`）が起動する。コンテナの中から DB へは、ホスト名 `db`、ポート `5432` でつながる
- コンテナの中でコマンドを実行するには `devcontainer exec --workspace-folder . <コマンド>`、シェルを開くには `devcontainer exec --workspace-folder . bash`

| やりたいこと | コマンド（リポジトリのフォルダで実行） |
|---|---|
| 起動する | `devcontainer up --workspace-folder .` |
| 作り直す（Dockerfile などを変えたとき） | `devcontainer up --workspace-folder . --remove-existing-container` |
| 止める | `docker compose -p sans_devcontainer -f .devcontainer/compose.yaml stop` |

名前付きボリューム（Claude Code のログイン情報、GitHub の認証、SSH の鍵、キャッシュなど）は、作り直しても残る。ボリュームの名前にはプロジェクトごとの ID が入るので、ほかのプロジェクトの Dev Container とは混ざらない。

`-p` に渡す名前（compose のプロジェクト名）は `<リポジトリのフォルダ名>_devcontainer` になる。フォルダ名が `sans` なら `sans_devcontainer`。

### 完全に作り直す（ボリュームも消す）

環境が壊れたときなどに、ボリュームも含めて最初からやり直す手順。

**消えるもの**：Claude Code のログイン情報、GitHub の認証、git の名前とメールアドレス、SSH で登録した公開鍵と SSH のホスト鍵、Orca の作業ツリーとサーバーの識別情報（Orca でサーバーの登録の解除とつなぎ直しが要る）、DB のデータ、キャッシュ。作り直したあとは「4. 初回だけ行うこと」をやり直す。ホスト鍵が変わるので、Orca を使う PC の `known_hosts` の古い行も消す（下の手順5）。

1. コンテナと、compose が管理するボリューム・ネットワークを消す
   ```bash
   docker compose -p sans_devcontainer -f .devcontainer/compose.yaml down -v
   ```
2. 残っているボリュームを名前で確かめる。`devcontainer.json` の `mounts` で作るボリュームは、設定によっては `down -v` で消えずに残る
   ```bash
   docker volume ls --format '{{.Name}}' | grep '^sans_devcontainer_'
   ```
3. 表示された名前が、このプロジェクトのもの（`sans_devcontainer_` で始まる）だけであることを確かめてから、1つずつ名前を指定して消す
   ```bash
   docker volume rm <表示された名前> ...
   ```
4. 起動する
   ```bash
   devcontainer up --workspace-folder .
   ```
5. Orca を使う PC で、古いホスト鍵を `known_hosts` から消し、[Orca から SSH でつなぐ](orca-ssh.md) の手順2・3（公開鍵の登録と指紋の確認）をやり直す
   ```bash
   ssh-keygen -R "[127.0.0.1]:2222"
   ```
6. Orca の作業ツリーの記録が `.git` に残っていれば片付ける
   ```bash
   devcontainer exec --workspace-folder . git worktree prune
   ```

## 4. 初回だけ行うこと

### 4.1 Claude Code にログインする

```bash
devcontainer exec --workspace-folder . claude
```

Claude Code はリポジトリ（または作業ツリー）のいちばん上で始める（理由は [Orca から SSH でつなぐ](orca-ssh.md) の「Orca で Claude Code を起動するときの権限の設定」）。

起動したら `/login` でログインする。ログイン情報と設定は名前付きボリューム（`~/.claude`）に保存され、作り直しても残る。

Claude Code はアカウントやプロジェクトの設定を `~/.claude.json` に書く。ホームの直下はボリュームの外なので、Dockerfile で `~/.claude.json` を `~/.claude/.claude.json` へのリンクにしている。Claude Code が保存してもリンクのまま残り、中身はボリュームの中に書かれる（#20 で確かめた）。

### 4.2 GitHub の認証（fine-grained PAT）

コンテナの中では、このリポジトリだけに権限を絞った fine-grained の個人用アクセストークン（PAT）を使う。コンテナの中に置いた認証情報は、許可確認を省略して動く Claude Code から読めるため、持ち出されても影響が小さいトークンにする。

**トークンの作り方**（GitHub の Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token）

| 項目 | 設定 |
|---|---|
| Token name | `sans-devcontainer` など |
| Expiration | 30日程度 |
| Repository access | Only select repositories → `sans` だけ |
| Repository permissions | Contents・Pull requests・Issues・Workflows を Read and write（Metadata は自動で Read-only になる） |
| 付けない権限 | Administration（ルールセットなどの設定を変えられないようにする）。そのほかの権限も付けない |

Workflows は、`.github/workflows/` のファイルを変えたコミットを push するために要る。

**コンテナに登録する**

```bash
devcontainer exec --workspace-folder . bash
gh auth login            # GitHub.com → HTTPS → Paste an authentication token でトークンを貼る
gh auth setup-git        # git の push で gh の認証を使う
git config --global user.name "<名前>"
git config --global user.email "<GitHub の noreply のアドレス>"
```

コンテナにはキーリングがないため、`gh auth login` で「トークンが暗号化されずに保存される」と表示される。トークンは `~/.config/gh/hosts.yml`（名前付きボリューム）に保存される。このため、権限を絞ったトークンを使う。

有効期限が切れたら、トークンを作り直して `gh auth login` をやり直す。

git のグローバルの設定（名前、メールアドレス、`gh auth setup-git` が書く認証の設定）は `~/.config/git/config` に保存される。ここは名前付きボリュームなので、コンテナを作り直しても残る。個人の情報はリポジトリに書かれない。

- git は `~/.gitconfig` がなければ、`git config --global` でこのファイルに書く。環境変数（`GIT_CONFIG_GLOBAL`）で場所を決めないのは、Orca（SSH）から起動したプロセスに環境変数が渡らないため（#20）
- 何かのツールが `~/.gitconfig`（ボリュームの外）を作ると、`git config --global` はそちらに書くようになり、作り直すと消える。`ls ~/.gitconfig` で見つけたら、中身を `~/.config/git/config` に移して消す
- `~/.gitconfig` を `~/.config/git/config` へのリンクにしないのは、git が両方を読み、同じ設定を2回読むため

**GitHub Apps を選ばなかった理由**：GitHub Apps のトークンを発行するには、アプリの秘密鍵をコンテナに置く必要があり、個人の開発用には複雑なため。

### 4.3 Orca からつなぐ

[Orca から SSH でつなぐ](orca-ssh.md) の手順で行う。

### 4.4 API のローカルの設定を作る

```bash
cp apps/api/.env.example apps/api/.env
```

値は compose.yaml の DB（ローカル専用）に合わせてある。設定の項目は `apps/api/app/core/config.py` の `Settings` が正本。

## Playwright CLI のスキル

`.claude/skills/playwright-cli` は、Playwright に入っている CLI のスキル（`npx playwright cli install --skills` で入れたもの）。Claude Code が画面を開いて動きを確かめるときに、リポジトリの根から `npx playwright cli` を呼ぶ。Playwright をリポジトリの根に入れているのはこのため。Playwright の版を上げたら、同じコマンドでスキルを入れ直す。

## FastAPI の公式スキル

`.claude/skills/fastapi` は、`apps/api/.venv` の中の FastAPI に入っている公式スキル（`uvx library-skills` で入れるもの）へのリンク。FastAPI の版を上げると、スキルもその版のものになる。

`.venv` がない間（clone した直後や、Orca の作業ツリーで `uv sync` する前。#22）は、リンク先がないのでスキルは使えない。このとき Claude Code はエラーも警告も出さず、スキルの一覧に出ないだけ（確かめた）。`uv sync --project apps/api` の後に起動し直すと使える。

`uvx library-skills` は `apps/api` をプロジェクトの根として扱い、リンクを `apps/api/.claude/skills` に作る。ここは Claude Code を `apps/api` で起動したときにしか読まれない（Orca はリポジトリの根で開く）ため、リンクはリポジトリの根の `.claude/skills` に手で置いている。

## 5. 動作を確かめる

```bash
devcontainer exec --workspace-folder . bash -c 'uv run --no-project python --version && pnpm exec node --version && pnpm --version && claude --version'
devcontainer exec --workspace-folder . bash -c 'timeout 3 bash -c "</dev/tcp/db/5432" && echo "DB に接続できる"'
```

API（4.4 の後）：

```bash
cd apps/api
uv run pytest -n auto      # DB を使うテストも含む
uv run fastapi dev         # http://localhost:8000/api/v1/health と /docs
```

Web と E2E（リポジトリの根で）：

```bash
pnpm lint && pnpm --filter @sans/web typecheck && pnpm --filter @sans/web test
pnpm --filter @sans/web dev   # http://localhost:5173
pnpm e2e                      # ビルドして Chromium・WebKit で確かめる
```

E2E 用のブラウザは、コンテナを作るときに `post-create.sh` が入れる（名前付きボリューム `~/.cache/ms-playwright` に残る）。Playwright の版を上げたときは `pnpm exec playwright install --with-deps chromium webkit` を動かす。

API クライアント（API のスキーマ・パス・ルーターの関数名を変えたとき。4.4 の後に、リポジトリの根で）：

```bash
pnpm api-client:generate      # OpenAPI の書き出しと、packages/api-client の生成。生成物もコミットする
```

## コンテナイメージをローカルで試す

Dev Container の中では docker を使えない（PC の Docker のソケットを渡さないため。[ADR-0003](../adr/0003-use-dev-container.md)）。イメージのビルドと起動は CI（`images` のジョブ）で確かめる。ローカルで試すときは、**コンテナの外（WSL）**で、リポジトリの根から動かす。

```bash
docker build -f apps/api/Dockerfile -t sans-api .
docker build -f apps/web/Dockerfile -t sans-web .

docker network create sans-local
# api のヘルスチェックは DB を見ないので、DB の設定はダミーでよい
docker run -d --rm --name sans-api --network sans-local --network-alias api \
  -e DB_HOST=db.invalid -e DB_NAME=dummy -e DB_USER=dummy -e DB_PASSWORD=dummy sans-api
docker run -d --rm --name sans-web --network sans-local -p 8080:8080 \
  -e API_UPSTREAM=http://api:8000 sans-web

curl http://localhost:8080/api/v1/health   # nginx から api への中継
# 片付け
docker stop sans-web sans-api && docker network rm sans-local
```

ビルドの文脈はリポジトリの根なので、イメージに入れるファイルは `apps/<api|web>/Dockerfile.dockerignore` の許可リストで決める（[ADR-0007](../adr/0007-container-images.md)）。

## Node.js が2つ入っている理由

コンテナには Node.js が2つ入る。

| Node.js | 入れるもの | 使いどころ |
|---|---|---|
| Node の Feature が入れる LTS | Dev Container のビルド | pnpm と Claude Code を **インストールするためだけ**。npm のパッケージが入れる `claude` の実行ファイルは Node.js を使わない |
| プロジェクトの Node.js | pnpm（`package.json` の `devEngines.runtime` の版。実際の版は `pnpm-lock.yaml` に固定される） | プロジェクトのコマンド |

プロジェクトのコマンドは、必ず pnpm から実行する（`pnpm run ...`、`pnpm exec ...`）。そうすれば、`package.json` で決めた版の Node.js で動く。

## VS Code を使う場合（任意）

標準の手順は devcontainer CLI だが、VS Code で Dev Container を開くこともできる。

**Windows**
1. Windows に VS Code を入れる（<https://code.visualstudio.com/>）
2. 拡張機能「WSL」（`ms-vscode-remote.remote-wsl`）と「Dev Containers」（`ms-vscode-remote.remote-containers`）を入れる
3. WSL のターミナルでリポジトリのフォルダに移動し、`code .` で開く
4. コマンドパレット（`Ctrl+Shift+P`）で「Dev Containers: Reopen in Container」を実行する

**Mac**
1. VS Code を入れ、拡張機能「Dev Containers」を入れる
2. リポジトリのフォルダを開き、コマンドパレット（`Cmd+Shift+P`）で「Dev Containers: Reopen in Container」を実行する

## Mac での確認状況

Mac で上の手順どおりに動くかは、まだ確かめていない（#12）。
