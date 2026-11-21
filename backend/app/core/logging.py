"""NFR-MAIN-03: errors logged with time and context (correlation id, endpoint, actor)."""

from __future__ import annotations

import contextvars
import json
import logging
import sys
from datetime import UTC, datetime

from app.core.config import get_config

request_id_var: contextvars.ContextVar[str | None] = contextvars.ContextVar("request_id", default=None)
account_id_var: contextvars.ContextVar[str | None] = contextvars.ContextVar("account_id", default=None)


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        entry = {
            "time": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "request_id": request_id_var.get(),
            "account_id": account_id_var.get(),
        }
        for key in ("method", "path", "status"):
            if hasattr(record, key):
                entry[key] = getattr(record, key)
        if record.exc_info:
            entry["exception"] = self.formatException(record.exc_info)
        # ASCII-escaped so Arabic text never breaks a console with a legacy code page.
        return json.dumps(entry, ensure_ascii=True)


def configure_logging() -> None:
    root = logging.getLogger()
    if any(getattr(h, "_ne3meh", False) for h in root.handlers):
        return
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    handler._ne3meh = True  # type: ignore[attr-defined]
    root.addHandler(handler)
    root.setLevel(get_config().log_level)
