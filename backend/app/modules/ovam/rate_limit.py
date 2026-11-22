"""SD ED-13: public endpoints allow `rate_limit_per_minute` requests per minute per IP and per
email → 429 RATE_LIMITED. Counted in the database so several API instances share the count."""

from __future__ import annotations

from sqlalchemy import text

from app.core.clock import utcnow
from app.core.config import get_config
from app.core.db import unit_of_work
from app.core.errors import AppError

_UPSERT = text(
    "INSERT INTO rate_limit_counter (key, window_start, count) VALUES (:key, :window, 1) "
    "ON CONFLICT (key, window_start) DO UPDATE SET count = rate_limit_counter.count + 1 RETURNING count"
)


def check_rate_limit(*keys: str | None) -> None:
    """Counts one request for each key in the current minute; refuses when any key is over the limit.
    Runs in its own transaction so refused requests still count."""
    limit = get_config().rate_limit_per_minute
    window = utcnow().replace(second=0, microsecond=0)
    over = False
    with unit_of_work() as uow:
        for key in keys:
            if not key:
                continue
            count = uow.session.execute(_UPSERT, {"key": key[:300], "window": window}).scalar_one()
            over = over or count > limit
    if over:
        raise AppError("RATE_LIMITED")
