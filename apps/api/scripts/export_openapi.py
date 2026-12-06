"""OpenAPI の定義を packages/api-client/openapi.json に書き出す。

フロントエンドの API クライアントは、このファイルから生成する（ADR-0006）。
サーバーを起動せずにアプリから直接作るため、/openapi.json を公開しない設定のままで書き出せる。
apps/api で `uv run python -m scripts.export_openapi` として動かす（app を import するため）。
"""

import json
import warnings
from pathlib import Path

from app.main import app

OUTPUT = (
    Path(__file__).resolve().parents[3] / "packages" / "api-client" / "openapi.json"
)


def main() -> None:
    """OpenAPI の定義を、差分が読みやすいように整形して書く。"""
    # operationId の重複（クライアントの関数名の重複）などの警告で止める
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        schema = app.openapi()
    text = json.dumps(schema, ensure_ascii=False, indent=2) + "\n"
    OUTPUT.write_text(text, encoding="utf-8")
    print(f"書き出した：{OUTPUT}")


if __name__ == "__main__":
    main()
