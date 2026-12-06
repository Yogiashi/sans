---
paths:
  - "apps/api/**"
---

# api（FastAPI）

## 構成と依存の向き
理由：[ADR-0005](../../docs/adr/0005-api-feature-layers.md)

- 機能のコードは `app/features/<機能名>/` の `router.py`・`schemas.py`・`service.py`・`repository.py`・`models.py` に置く
- `app/core/` には技術的な共通処理だけを置く。`utils/`・`common/` は作らない
- import の向きは router → service → repository だけ。ほかの機能の処理は、その機能の service を呼ぶ
- repository を持つ機能を足したら、`pyproject.toml` の `[tool.importlinter]` にある protected の契約の例をコピーし、その機能の名前で1つ足す
- 確かめ方：`uv run lint-imports`

## フロントエンドの API クライアント
理由：[ADR-0006](../../docs/adr/0006-generate-api-client-from-openapi.md)

- スキーマ・パス・ルーターの関数名を変えたら、リポジトリのルートで `pnpm api-client:generate` を動かし、生成物もコミットする
- ルーターの関数名は OpenAPI の operationId（生成する SDK の関数名）になる。機能をまたいで重複させない（書き出しで止まる）

## 大きさと複雑さ
| 確かめるもの | 上限 | 道具 |
|---|---|---|
| 関数の複雑さ（分岐の多さ。循環的複雑度） | 10 | Ruff の C901 |
| 関数の文の数（**行数ではない**。空行・コメント・折り返しは数えない） | 50 | Ruff の PLR0915 |
| ファイルの行数 | 300行で警告、500行で失敗 | `uv run python scripts/check_file_lines.py`（Ruff に規則がないため） |

上限に当たったら、上限を上げたり `noqa` で外したりせず、関数・ファイルを分ける。

## Ruff の規則
`pyproject.toml` の `[tool.ruff.lint]` で選んでいる規則と理由：

| 規則 | 理由 |
|---|---|
| E・W・F | 書き方の誤りと、未使用の import・未定義の名前などのほぼ確実なバグ。E501（行の長さ）は ruff format に任せて外す（日本語のコメント・文字列を無理に折らないため） |
| I・UP・SIM | import の順番、Python 3.14 の書き方、冗長な書き方。多くは自動で直せる |
| B | 可変の既定値など、よくあるバグ |
| ASYNC | 非同期の関数の中のブロッキングな呼び出し（外部への通信が多く、非同期で書くため） |
| N | 命名の規則（snake_case など） |
| C901・PLR0915 | 上の「大きさと複雑さ」 |
| D101・D102・D103 | 公開するクラス・メソッド・関数の docstring（テストは除く）。モジュール・パッケージの docstring（D100・D104）は求めない |
| S | `shell=True`、組み立てた SQL、`eval`・`pickle`、`0.0.0.0` での待ち受けなど、Gitleaks では見つからない危険な書き方。テストでは S101（assert）を外す |
| FAST | FastAPI の推奨の書き方（`Depends` を `Annotated` で書くなど） |

規則を外すときは、`pyproject.toml` に理由を書いて個別に外す。

## エラー
理由：[ADR-0004](../../docs/adr/0004-api-error-format.md)

- エラーは `HTTPException` を投げる。応答の形（RFC 9457）は `app/core/errors.py` がそろえる
- 想定外の例外の内容や、送られてきた値を、応答の `detail` に入れない
