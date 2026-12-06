# ADR-0005: API は機能ごとのフォルダに分け、層の依存の向きを import-linter で守らせる

- 状態：採用
- 日付：2026-12-06
- 関連：#25、#24、[api のルール](../../.claude/rules/api.md)

## 背景
API のコードの置き方と、ファイルどうしの依存の向きを、機能を足し始める前に決める必要があった。
AI がコードを書くので、決まりを文章で伝えるだけでなく、破ったら CI で止まるようにしたい。

## 決定
- `apps/api/app/features/<機能名>/` に、その機能の `router.py`・`schemas.py`・`service.py`・`repository.py`・`models.py` を置く
- `apps/api/app/core/` には技術的な共通処理（設定、DB の接続、エラーの形式など）だけを置く。`utils/`・`common/` のような何でも入るフォルダは作らない
- 依存の向きは router → service → repository だけにする
  - 下の層から上の層を import しない
  - router から repository を直接 import しない
  - ほかの機能の repository を import しない。ほかの機能の処理は、その機能の service を呼ぶ
  - core は機能を import しない
- これらを import-linter の契約（`apps/api/pyproject.toml`）で確かめ、CI で止める
  - 上の3つ（層の向き・router からの直接の import・core）は、ワイルドカードで全機能まとめて1つずつの契約にする
  - 「ほかの機能の repository」は、repository を持つ機能を作るたびに protected の契約を1つ足す

## 理由
- 機能ごとにまとめると、1つの機能の変更が1つのフォルダに収まり、AI にも人にも読む範囲が分かりやすい
- 層の向きが決まっていると、テストで repository を差し替えやすく、DB の処理が router に紛れ込まない
- ほかの機能の repository を直接使うと、その機能の業務の決まり（service）を飛ばしてデータを読み書きできてしまう
- import-linter のワイルドカードでは「同じ機能の service だけ許す」を1つの契約で書けない（`app.features.*.service` は、どの機能の service にも当たる）ため、機能ごとに契約を足す

## 検討した他の案
- 層ごとのフォルダ（`routers/`・`services/`・`repositories/`）：1つの機能の変更が複数のフォルダに散らばる
- 文章のルールだけで守る：破っても止まらない
- 「同じ機能だけ許す」を import-linter の独自の契約の型や、grimp を使うテストで書く：足し忘れはなくなるが、骨組みの段階でコードが増える。#24 で、最初に repository を持つ機能を作るときに検討する

## 影響
- repository を持つ機能を作るときに、protected の契約を足す手間がある。足し忘れると、ほかの機能からの import は止まらない（#24）
- 2つ以上の機能で使う業務の処理は、どちらかの機能の service に置き、もう一方から呼ぶ。技術的な処理になったら core に移す
