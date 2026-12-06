from fastapi import APIRouter

from app.features.health.schemas import HealthResponse

router = APIRouter(prefix="/api/v1", tags=["health"])


@router.get("/health")
async def get_health() -> HealthResponse:
    """アプリが動いているかを返す。

    DB は見ない。DB が一時的に止まっただけで、デプロイの確認がアプリを前の版に戻さないようにするため。
    """
    return HealthResponse(status="ok")
