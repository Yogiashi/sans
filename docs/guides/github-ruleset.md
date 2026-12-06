# GitHub のルールセット

main ブランチの保護は、GitHub のルールセットで行う。設定の正本は GitHub の設定そのもので、リポジトリには JSON などの写しを置かない（[書き分けのルール](writing-rules.md)）。
このガイドには、各保護を選んだ理由、現在の設定の確認方法、今後の手順を書く。

## 各保護を選んだ理由

| 保護 | 理由 |
|---|---|
| main への変更は PR 経由だけにする | main への変更をすべて PR にして、CI とレビューを必ず通すため。PR の説明が「なぜ」の記録になるため |
| 強制 push を禁止する | main の履歴を書き換えると、`git bisect` や `git revert` で原因を追えなくなるため |
| ブランチの削除を禁止する | main を誤って消すのを防ぐため |
| 承認の人数は0にする | 現在は個人開発で、GitHub では自分の PR を自分で承認できないため。代わりに、レビュー用エージェントの結果を PR に残す。チーム開発では1以上にする |
| 所有者も例外にしない | 所有者も PR を通すことで、CI と記録が必ず残るようにするため |
| マージ方法はマージコミットだけにする | [ADR-0002](../adr/0002-use-merge-commits.md) のとおり |
| 「直線的な履歴を必須」（linear history）は使わない | マージコミットを使う方針と両立しないため |
| fork からの PR のワークフローは承認制にする | 公開リポジトリのため、外部の人の PR で、承認する前にワークフローが動かないようにする |
| 必須チェックは `all-checks-passed` だけにする | CI のジョブが増えたり名前が変わったりしても、ルールセットを毎回直さずに済むため。また、変更がない部分のジョブがスキップされたときに、個別に必須にしているとマージできなくなるため |
| マージ後にブランチを自動で削除する | マージ済みのブランチが溜まるのを防ぐため。変更の内容はマージコミットと PR に残り、ブランチは PR の画面から復元できる |

## 現在の設定の確認方法

- ルールセット：リポジトリの Settings → Rules → Rulesets（一覧は <https://github.com/Yogiashi/sans/rules>）
- マージ方法とブランチの自動削除：Settings → General → Pull Requests
- fork からの PR のワークフローの承認：Settings → Actions → General
- コマンドで見る場合：`gh api repos/Yogiashi/sans/rulesets`（一覧）、`gh api repos/Yogiashi/sans/rulesets/<ID>`（中身）

## `all-checks-passed` を必須チェックに追加する手順

CI のワークフローを追加する PR（`all-checks-passed` のジョブを含む）で、`all-checks-passed` が一度動いたあとに行う。一度も動いていないチェックは、選択肢に出てこないため。

1. Settings → Rules → Rulesets を開き、main を対象にしたルールセットを選ぶ
2. 「Require status checks to pass」を有効にする
3. 「Add checks」で `all-checks-passed` を検索して追加する（ソースは GitHub Actions）
4. 「Save changes」で保存する
5. 確認：テストをわざと落とした PR で、`all-checks-passed` が失敗してマージボタンが押せないことを確かめる

## CI のジョブを足すとき

ルールは [.claude/rules/ci.md](../../.claude/rules/ci.md) を参照。

必須チェックは `all-checks-passed` だけなので、`all-checks-passed` の `needs` に入っていないジョブは、失敗してもマージを止めない。加え忘れると、新しいジョブが失敗していてもマージできてしまう。

## チーム開発で使うときの注意

- **CODEOWNERS で `.github/` の変更に管理者のレビューを必須にする案**：`.github/` には、ワークフロー、PR テンプレート、CODEOWNERS 自体が入る。チームで使うときは、`.github/CODEOWNERS` に `/.github/ @<管理者のチーム>` を書き、ルールセットの「Require review from Code Owners」を有効にすると、これらの変更に管理者の確認を入れられる
- **ルールセットを CI で自動適用しない理由**：設定の正本を GitHub の設定に1つだけにし、リポジトリの写しとの二重管理を避けるため
