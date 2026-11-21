from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.db import get_session
from app.core.errors import AppError, ErrorCode

router = APIRouter(tags=["health"])


@router.get("/health")
def health(session: Session = Depends(get_session)) -> dict[str, str]:
    """Liveness plus a database round trip. 503 SERVICE_UNAVAILABLE when the database is down."""
    try:
        session.execute(text("SELECT 1"))
    except SQLAlchemyError:
        raise AppError(ErrorCode.SERVICE_UNAVAILABLE) from None
    return {"status": "ok", "database": "ok"}
