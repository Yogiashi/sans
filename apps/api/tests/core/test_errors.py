import logging

import pytest
from fastapi import FastAPI, HTTPException
from fastapi.testclient import TestClient

from app.core.errors import PROBLEM_MEDIA_TYPE, register_exception_handlers

INTERNAL_DETAIL = "internal detail of the exception"


@pytest.fixture
def client() -> TestClient:
    app = FastAPI()
    register_exception_handlers(app)

    @app.get("/conflict")
    async def conflict() -> None:
        raise HTTPException(status_code=409, detail="すでにある")

    @app.get("/items/{item_id}")
    async def get_item(item_id: int) -> dict[str, int]:
        return {"item_id": item_id}

    @app.get("/boom")
    async def boom() -> None:
        raise RuntimeError(INTERNAL_DETAIL)

    # 500 のときも、テストのクライアントに例外を投げさせず応答を受け取る
    return TestClient(app, raise_server_exceptions=False)


def test_http_exception_is_returned_as_problem_details(client: TestClient) -> None:
    response = client.get("/conflict")

    assert response.status_code == 409
    assert response.headers["content-type"] == PROBLEM_MEDIA_TYPE
    assert response.json() == {
        "type": "about:blank",
        "title": "Conflict",
        "status": 409,
        "detail": "すでにある",
    }


def test_unknown_path_is_returned_as_problem_details(client: TestClient) -> None:
    response = client.get("/no-such-path")

    assert response.status_code == 404
    assert response.json()["title"] == "Not Found"


def test_validation_error_does_not_echo_the_input(client: TestClient) -> None:
    response = client.get("/items/not-a-number")

    body = response.json()
    assert response.status_code == 422
    assert body["title"] == "Unprocessable Content"
    assert body["errors"][0]["loc"] == ["path", "item_id"]
    assert "not-a-number" not in response.text


def test_unexpected_error_hides_details_but_logs_them(
    client: TestClient, caplog: pytest.LogCaptureFixture
) -> None:
    with caplog.at_level(logging.ERROR):
        response = client.get("/boom")

    assert response.status_code == 500
    assert response.headers["content-type"] == PROBLEM_MEDIA_TYPE
    assert response.json() == {
        "type": "about:blank",
        "title": "Internal Server Error",
        "status": 500,
        "detail": "サーバーでエラーが起きました",
    }
    assert INTERNAL_DETAIL not in response.text
    assert INTERNAL_DETAIL in caplog.text
