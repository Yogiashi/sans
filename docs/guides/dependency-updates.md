# 依存パッケージの更新

何を Dependabot で上げ、何を手で上げるか、とその理由は [ADR-0008](../adr/0008-dependency-updates.md) にある。このガイドには手順を書く。

## Dependabot の PR を見る（毎週月曜）

1. CI（`all-checks-passed`）が通っているかを見る。落ちていれば、原因を直す PR を別に作るか、その版を見送る
2. PR の本文の変更履歴（リリースノート）で、壊れる変更・非推奨の情報がないかを見る
3. major の PR は、変更履歴の移行の手順を読み、コードの修正が要るなら別の PR にする
4. Docker の PR は、上げる先のイメージのタグの公開日を確かめ、公開から7日たっていなければマージせずに待つ（Docker では Dependabot の cooldown が効かないことがあるため。[ADR-0008](../adr/0008-dependency-updates.md#追記2026-12-07)）。確かめ方は下の表
5. 問題がなければマージする

| レジストリ | コマンドで確かめる | ブラウザで確かめる（ログインは要らない） |
|---|---|---|
| Docker Hub（`node`・`nginx`・`debian`・`postgres` など） | `curl -fsS "https://hub.docker.com/v2/repositories/library/<イメージ>/tags/<タグ>" \| jq -r .tag_last_pushed` | `https://hub.docker.com/_/<イメージ>/tags` でタグを検索し、「Last pushed」を見る |
| MCR（`mcr.microsoft.com/devcontainers/base`） | `curl -fsS "https://mcr.microsoft.com/api/v1/catalog/devcontainers/base/tags?reg=mar" \| jq -r '.[] \| select(.name=="<タグ>") \| .lastModifiedDate + " " + .digest'`。digest が PR の digest と同じかも見る | `https://mcr.microsoft.com/en-us/artifact/mar/devcontainers/base/tags` の「Filter」にタグを入れ、「Last Published」と「Digest」を見る |
| GHCR（`ghcr.io/astral-sh/uv`） | タグの公開日を読むには `gh` に `read:packages` の権限が要る。uv はリリースと同時にイメージを公開するので、リリースの日付で代える：`gh api repos/astral-sh/uv/releases/tags/<版> -q .published_at` | `https://github.com/astral-sh/uv/pkgs/container/uv/versions` で版を探し、「Published … ago」を見る |

MCR の API はサイトが内部で使うもので、公式の文書がない。使えなくなったら、イメージを作っている [devcontainers/images](https://github.com/devcontainers/images/releases) のリリースの日付で代える（2026-11-20 のリリース（v0.4.39）では、約40分後に MCR に公開されていた）：`gh api repos/devcontainers/images/releases/latest -q '.tag_name + " " + .published_at'`

### uv のイメージの更新が2つの PR に分かれ、CI の「Check uv version」で止まったとき

uv の版と digest は `.devcontainer/Dockerfile` と `apps/api/Dockerfile` の2か所にあり、Dependabot は1つの PR で上げるよう設定している。それでも2つの PR に分かれると、どちらの PR も片方だけを上げるので、CI の images のジョブの「Check uv version」で止まる。

1. 2つの PR を、マージせずに閉じる
2. main から作業ブランチを作り、2つの Dockerfile の `FROM ghcr.io/astral-sh/uv:<版>@sha256:<digest>` を、同じ版と digest に同じコミットで書き換える（版と digest は閉じた PR の差分からそのまま写す）
3. `chore(deps): …` の PR を手で作る

Dependabot のブランチに人が push して直さないのは、人が push すると、Dependabot がその PR を更新しなくなる（あとで新しい版が出ても追いかけなくなる）ため。

## Dependabot で上げないものを確かめる（月に1回、その月の最初の月曜）

Dependabot の PR を見るついでに行う。公開から7日たっていない版は、Dependabot のクールダウンと同じ考え方で見送る。

| 対象 | 使っている版の場所 | 最新の安定版の確かめ方 |
|---|---|---|
| Terraform | `.devcontainer/devcontainer.json` の Feature の `version` | `curl -fsS https://checkpoint-api.hashicorp.com/v1/check/terraform \| jq -r .current_version` |
| Azure CLI | 同上 | `gh api repos/Azure/azure-cli/releases/latest -q '.tag_name + " " + .published_at'` |
| pnpm | `package.json` の `packageManager` | `npm view pnpm@11 version`（公開日は `npm view pnpm time --json \| jq -r '.["<版>"]'`）。pnpm 12 には上げない（#10） |
| Node | `package.json` の `devEngines` | 最新の LTS：`curl -fsS https://nodejs.org/dist/index.json \| jq -r '[.[] \| select(.lts != false)][0] \| .version + " " + .lts + " " + .date'`。major が今と違えば、新しい LTS に移るかを検討する。`apps/web/Dockerfile` の node のイメージ（Dependabot が上げる）と同じ版を下限にする |
| nginx | `apps/web/Dockerfile` の `nginx:<版>-alpine`（patch は Dependabot が上げる） | 最新の安定版：`curl -fsS https://nginx.org/en/download.html \| grep -o 'Stable version.\{0,300\}' \| grep -o 'nginx-[0-9.]*[0-9]' \| head -1`（ブラウザでは <https://nginx.org/en/download.html> の「Stable version」）。2つ目の数字が今より新しい偶数の系列（1.32 など）なら、移行を検討する。奇数の系列（開発版）には上げない |
| PostgreSQL | `compose.yaml`・`.github/workflows/ci.yml` の `postgres:<major>` | `curl -fsS "https://hub.docker.com/v2/repositories/library/postgres/tags?page_size=100" \| jq -r '[.results[].name \| select(test("^[0-9]+$"))] \| sort_by(tonumber) \| last'`。major のタグなので、新しい major が出たときだけ考える |

新しい版があったとき：

- Terraform・Azure CLI・pnpm・Node：版を書き換え、`chore(deps): …` の PR を作る。Dev Container を作り直し、テストが通ることを確かめる
  - pnpm は `packageManager` を書き換えたあと `pnpm install` を動かし、`pnpm-lock.yaml` に差が出ればそれも含める
- nginx の新しい安定版の系列：`apps/web/Dockerfile` のタグと digest を書き換え、`chore(deps): …` の PR を作る。Dev Container には Docker がないので、digest は WSL で `docker buildx imagetools inspect nginx:<版>-alpine` を動かして取る。CI の images のジョブで、中継と配信の確認が通ることを見る
- PostgreSQL の新しい major：すぐには上げず、本番の DB で使えるかと、データの移行の手順を検討する Issue を作る

上げるものがなければ、何もしなくてよい。
