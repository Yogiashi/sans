# ADR-0008: 依存パッケージを Dependabot で更新する

- 状態：採用
- 日付：2026-12-07
- 関連：#37、#38、[ADR-0007](0007-container-images.md)、#10、[依存パッケージの更新](../guides/dependency-updates.md)

## 背景
依存パッケージ（Python・Node のパッケージ、GitHub Actions、コンテナイメージ、Dev Container の Feature、コミット前のフック）は、版をすべて固定している（ロックファイル、Actions のコミットの SHA、イメージの digest、フックの `rev` の SHA）。
固定すると、同じ版で何度でも同じ結果になる。一方、上げる作業を忘れると、古い版や脆弱性のある版が残り続ける。上げる作業を自動にする必要があった。

## 決定
`.github/dependabot.yml` で、次のように Dependabot に更新の PR を作らせる。

- **対象**
  - `uv`：`apps/api`
  - `npm`：ルート（pnpm のワークスペース全体）
  - `github-actions`
  - `docker`：`apps/api`、`apps/web`、`.devcontainer` の Dockerfile
  - `devcontainers`：Dev Container の Feature
  - `pre-commit`：`.pre-commit-config.yaml` のフック
- **頻度**：週1回（月曜 9時、日本時間）
- **まとめ方**：種類（エコシステム）ごとに、minor と patch の更新を1つの PR にまとめる。major の更新は1つずつ別の PR にする
- **クールダウン**：公開から7日たった版だけを出す（すべての種類で同じ日数）。セキュリティ更新にはかからない（GitHub の仕様）
- **件名**：`chore(deps): …` にする。件名が英語になるのは例外として認める
- **Dependabot で上げないもの**は、**月に1回**（その月の最初の月曜、Dependabot の PR を見るついで）に、最新の安定版を手で確かめる。手順は [依存パッケージの更新](../guides/dependency-updates.md) に書く
  - `postgres:18`（`compose.yaml` と CI の services）
  - Dev Container の Feature の `version` の値（Terraform、Azure CLI）
  - `package.json` の `packageManager`（pnpm）と `devEngines`（Node）

## 理由
- 週1回にまとめると、更新の PR を見る手間が週1回で済む。毎日だと PR が多すぎて、見ずにマージするようになる
- major は壊れる変更を含むことがある。minor・patch と一緒にすると、major のせいで CI が落ちたときに、ほかの更新まで止まる
- クールダウン：公開直後の版には、すぐに見つかる不具合や、乗っ取られたアカウントから公開された悪意のある版が混じることがある。数日待つと、多くは取り下げや修正版が出たあとになる。種類によっては major・minor・patch ごとの日数を指定できないため、全部を7日にそろえる
- pnpm 11 は、公開から1日たっていない版を既定で入れない。クールダウン（7日）のほうが長いので、Dependabot が出す版を pnpm が断ることはない。推移的な依存は、Dependabot の中で動く pnpm が自分で1日の待ちを守る
- 件名：Dependabot は件名を日本語で書けない。種類と範囲（`chore(deps)`）はルールどおりにでき、履歴の中で依存の更新だと分かる
- Dependabot で上げないもの
  - `postgres:18`：major だけのタグで、上げるとデータの移行が要る。本番の DB の版と合わせて、計画して上げる
  - Feature の `version`：Dependabot が上げるのは Feature そのものの major だけで、Feature に渡す `version` の値は上げない
  - `packageManager`・`devEngines`：Dependabot はこの2つを上げない
- 手で確かめる時期を決めるのは、「気づいたときに上げる」では実際には気づかずに古くなり、Dependabot を入れた理由と食い違うため。Dependabot の PR を見る日に合わせると、別の予定を作らずに済む。月1回にするのは、対象が少なく、どれも数か月で大きく古くなるものではないため
- Dev Container の土台のイメージ（`mcr.microsoft.com/devcontainers/base:trixie`）は digest で固定する。作り直すたびに中身が変わらないようにするためで、ほかのイメージと同じ考え方（ADR-0007）。タグに版の番号がないので、Dependabot はタグを上げず、digest だけを上げる見込み
- uv の版は、Dev Container と api のイメージの Dockerfile の2か所に書いている。どちらも `FROM ghcr.io/astral-sh/uv:<版>@sha256:… AS uv` の形にそろえ、Dependabot が同じ PR で上げるようにする（`COPY --from=<イメージ>` の形は Dependabot が上げるか文書で確かめられなかった）

## 検討した他の案
- Renovate：設定の自由度は高いが、GitHub の機能（セキュリティ更新、依存グラフ）と一緒に使える Dependabot で足りる
- すべての更新を1つの PR にまとめる：1つの更新で CI が落ちると、全部が止まる
- 毎日の更新：PR が多く、見る手間が増える
- クールダウンなし：公開直後の不具合や悪意のある版を、そのまま取り込むおそれがある
- Dependabot で上げないものの新しい版を自動で知らせる：今は対象が少なく、手で確かめれば足りる。仕組みは #38 で検討する

## 影響
- 週に数本の PR が来る。CI が通れば、変更履歴を確かめてマージする
- セキュリティ更新にはクールダウンがかからないため、公開から1日以内の修正版は pnpm が断り、PR が1日遅れることがある。許容する
- 月に1回、手で確かめる作業が増える（数分の見込み）
- **次のときに見直す**
  - Dependabot が `devcontainers/base:trixie` の digest を上げないと分かったとき：月1回の手で確かめる対象に足し、その理由をここに書く
  - 手で確かめる対象が増えたとき、または確かめ忘れて古くなったことがあったとき：自動で知らせる仕組み（#38）
  - pnpm 12 に移るとき（#10）：ロックファイルの形式が変わり、セキュリティのアラートが作られなくなるため
