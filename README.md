# sans

声で話しかけると AI が考えて答える個人用アシスタントです。Google カレンダーと Google ToDo リスト（Google Tasks）を声で操作できます。
あわせて、チーム開発を前提とした AI 駆動開発の枠組み（ルール、フック、スキル、CI など）を、このリポジトリで作りながら検証します。

> **構築中**：現在、開発環境と枠組みの土台を作っています。

## 環境構築

開発は Dev Container の中で行います。Docker と devcontainer CLI を用意し、リポジトリのフォルダで次を実行します。

```bash
devcontainer up --workspace-folder .
```

詳しい手順（Windows・Mac、初回の設定、エディタの接続）は [環境構築](docs/guides/setup.md) にあります。

コンテナを作ると、コミット前のチェック（[prek](https://github.com/j178/prek) で実行。設定は `.pre-commit-config.yaml`）が自動で有効になり、API の依存も入ります。

## 技術スタック

| 対象 | 使うもの |
|---|---|
| API | Python、FastAPI、SQLAlchemy（非同期）、Alembic、uv |
| DB | PostgreSQL |
| API のチェック | Ruff、ty、import-linter、pytest |

## ディレクトリ構成

| ディレクトリ | 役割 |
|---|---|
| `apps/api/` | API（FastAPI）。機能ごとのフォルダの決まりは [ADR-0005](docs/adr/0005-api-feature-layers.md) |
| `.devcontainer/` | 開発環境（Dev Container）の定義 |
| `docs/` | 仕様書（`specs/`）、設計判断の記録（`adr/`）、ガイド（`guides/`） |
| `.claude/` | Claude Code の設定とルール |
| `.github/` | GitHub の設定（CI のワークフロー（`workflows/`）、PR テンプレートなど） |
