from collections.abc import AsyncIterator
from functools import lru_cache

from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.core.config import get_settings


@lru_cache
def get_engine() -> AsyncEngine:
    """アプリ全体で1つの非同期エンジンを返す。

    import の時点では作らない（設定のない環境でも import でき、テストで差し替えられるようにするため）。
    """
    # 接続が切れていても、使う前に確かめてつなぎ直す
    return create_async_engine(get_settings().database_url, pool_pre_ping=True)


@lru_cache
def get_sessionmaker() -> async_sessionmaker[AsyncSession]:
    """get_engine() のエンジンに結び付いたセッションの作り方を返す。"""
    return async_sessionmaker(get_engine(), expire_on_commit=False)


async def get_session() -> AsyncIterator[AsyncSession]:
    """FastAPI の依存として、リクエストごとのセッションを渡す。"""
    async with get_sessionmaker()() as session:
        yield session
