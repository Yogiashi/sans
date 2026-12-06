from fastapi import FastAPI
from fastapi.routing import APIRoute

from app.core.config import Settings, get_settings
from app.core.errors import register_exception_handlers
from app.features.health.router import router as health_router


def generate_operation_id(route: APIRoute) -> str:
    """OpenAPI の operationId を関数名にする。

    生成する API クライアントの関数名になるため、短く読みやすくする（既定ではパスと HTTP メソッドが付く）。
    重複すると FastAPI が警告し、pytest の設定（警告はエラー）で止まる。
    """
    return route.name


def create_app(settings: Settings | None = None) -> FastAPI:
    """FastAPI のアプリを作る。テストでは設定を渡して作り分ける。"""
    settings = settings or get_settings()
    # 無効にするときは、画面（/docs・/redoc）だけでなく API の定義（/openapi.json）も公開しない
    docs_enabled = settings.api_docs_enabled
    app = FastAPI(
        title="sans API",
        docs_url="/docs" if docs_enabled else None,
        redoc_url="/redoc" if docs_enabled else None,
        openapi_url="/openapi.json" if docs_enabled else None,
        generate_unique_id_function=generate_operation_id,
    )
    register_exception_handlers(app)
    app.include_router(health_router)
    return app


app = create_app()
