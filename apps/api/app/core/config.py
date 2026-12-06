from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy import URL

# 項目を足したら .env.example にも足す（tests/core/test_config.py で食い違いを確かめる）
ENV_FILE = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    """アプリの設定。値はすべて環境変数（ローカルでは apps/api/.env）から読む。

    本番かどうかをコードの中で判定せず、環境ごとの違いはすべてここの値で表す。
    """

    model_config = SettingsConfigDict(env_file=ENV_FILE, extra="ignore")

    # 設定を忘れても公開されない側に倒す
    api_docs_enabled: bool = False

    db_host: str
    db_port: int = 5432
    db_name: str
    db_user: str
    db_password: SecretStr
    # Azure では TLS が必須なので、既定は暗号化を求める側にする
    db_sslmode: Literal["disable", "prefer", "require", "verify-ca", "verify-full"] = (
        "require"
    )

    @property
    def database_url(self) -> URL:
        """SQLAlchemy（psycopg 3、非同期）用の接続先。"""
        return URL.create(
            "postgresql+psycopg",
            username=self.db_user,
            password=self.db_password.get_secret_value(),
            host=self.db_host,
            port=self.db_port,
            database=self.db_name,
            query={"sslmode": self.db_sslmode},
        )


@lru_cache
def get_settings() -> Settings:
    """設定を1回だけ読み、以後は同じものを返す。"""
    return Settings()
