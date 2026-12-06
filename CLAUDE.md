# CLAUDE.md

sans 固有のルール。プロジェクトの概要は [README.md](README.md)。共通のルールは `.claude/rules/` にある（自動で読み込まれる）。

## 作業を始める前に
- 依頼書と計画は `/workspaces/sans/.private/` にある。作業ツリー（Orca など）にはコピーされないので、絶対パスで読む
- 現在の計画（`/workspaces/sans/.private/phase1a-plan.md`）を毎回読み、計画のどの段階かを確かめる
- 依頼書（`/workspaces/sans/.private/sans-開発依頼書.md`）は全部を読まず、作業に必要な節だけを読む（約54KB あるため）
- 依頼書の不明点・矛盾は、推測で進めずに質問する
- 依頼書にない機能を追加しない

## 禁止
- `.private/` をコミットしない
- 会社に関する情報（契約・権限・予算・社内のシステムなど）を、リポジトリ・Issue・PR・コミットに書かない
- `terraform apply` / `terraform destroy` を実行しない
- `--dangerously-skip-permissions` を Dev Container の外で使わない
