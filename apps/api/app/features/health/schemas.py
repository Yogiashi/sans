from typing import Literal

from pydantic import BaseModel


class HealthResponse(BaseModel):
    """ヘルスチェックの応答。"""

    status: Literal["ok"]
