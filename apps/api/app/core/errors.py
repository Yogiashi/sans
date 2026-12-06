"""エラーの応答を RFC 9457（application/problem+json）の形にそろえる。ADR-0004 参照。"""

import logging
from collections.abc import Mapping
from http import HTTPStatus
from typing import Any, cast

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

PROBLEM_MEDIA_TYPE = "application/problem+json"

logger = logging.getLogger(__name__)


def problem_response(
    status_code: int,
    detail: str | None = None,
    headers: Mapping[str, str] | None = None,
    **extensions: Any,
) -> JSONResponse:
    """RFC 9457 の形のエラーの応答を作る。

    type は about:blank にし、title は HTTP のステータスの名前にする（RFC 9457 の 4.2.1）。
    """
    body: dict[str, Any] = {
        "type": "about:blank",
        "title": HTTPStatus(status_code).phrase,
        "status": status_code,
    }
    if detail is not None:
        body["detail"] = detail
    body.update(extensions)
    return JSONResponse(
        body, status_code=status_code, headers=headers, media_type=PROBLEM_MEDIA_TYPE
    )


# Starlette の型では、ハンドラーの引数は Exception と定義されている。登録した型の例外だけが渡るので cast する
async def _handle_http_exception(_request: Request, exc: Exception) -> JSONResponse:
    exc = cast(StarletteHTTPException, exc)
    detail = exc.detail if isinstance(exc.detail, str) else None
    return problem_response(exc.status_code, detail, headers=exc.headers)


async def _handle_validation_error(_request: Request, exc: Exception) -> JSONResponse:
    exc = cast(RequestValidationError, exc)
    # 送られてきた値（input）は返さない。パスワードなどをそのまま応答やログに写さないため
    errors = [
        {"loc": list(error["loc"]), "msg": error["msg"], "type": error["type"]}
        for error in exc.errors()
    ]
    return problem_response(
        HTTPStatus.UNPROCESSABLE_CONTENT,
        "リクエストの内容が正しくありません",
        errors=errors,
    )


async def _handle_unexpected_error(request: Request, _exc: Exception) -> JSONResponse:
    # 例外の内容やスタックトレースは応答に入れず、ログにだけ残す（ADR-0004）
    logger.exception("想定外のエラー: %s %s", request.method, request.url.path)
    return problem_response(
        HTTPStatus.INTERNAL_SERVER_ERROR, "サーバーでエラーが起きました"
    )


def register_exception_handlers(app: FastAPI) -> None:
    """アプリにエラーの形をそろえる例外ハンドラーを登録する。"""
    app.add_exception_handler(StarletteHTTPException, _handle_http_exception)
    app.add_exception_handler(RequestValidationError, _handle_validation_error)
    app.add_exception_handler(Exception, _handle_unexpected_error)
