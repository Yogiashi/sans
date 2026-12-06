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

## エラー
理由：[ADR-0004](../../docs/adr/0004-api-error-format.md)

- エラーは `HTTPException` を投げる。応答の形（RFC 9457）は `app/core/errors.py` がそろえる
- 想定外の例外の内容や、送られてきた値を、応答の `detail` に入れない
