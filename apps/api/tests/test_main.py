import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.main import create_app

DOC_PATHS = ["/docs", "/redoc", "/openapi.json"]


def make_client(*, api_docs_enabled: bool) -> TestClient:
    settings = get_settings().model_copy(update={"api_docs_enabled": api_docs_enabled})
    return TestClient(create_app(settings))


@pytest.mark.parametrize("path", DOC_PATHS)
def test_docs_are_hidden_when_disabled(path: str) -> None:
    response = make_client(api_docs_enabled=False).get(path)
    assert response.status_code == 404


@pytest.mark.parametrize("path", DOC_PATHS)
def test_docs_are_served_when_enabled(path: str) -> None:
    response = make_client(api_docs_enabled=True).get(path)
    assert response.status_code == 200


def test_docs_are_disabled_when_not_configured(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.delenv("API_DOCS_ENABLED", raising=False)
    db = get_settings()
    settings = Settings(
        _env_file=None,
        db_host=db.db_host,
        db_name=db.db_name,
        db_user=db.db_user,
        db_password=db.db_password,
    )

    response = TestClient(create_app(settings)).get("/openapi.json")

    assert response.status_code == 404


def test_operation_ids_are_function_names() -> None:
    # 生成する API クライアントの関数名になるため（scripts/export_openapi.py）
    schema = create_app().openapi()

    assert schema["paths"]["/api/v1/health"]["get"]["operationId"] == "get_health"
