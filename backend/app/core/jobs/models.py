from __future__ import annotations

from datetime import datetime
from enum import StrEnum
from typing import Any

from sqlalchemy import Index, String, Text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk


class JobStatus(StrEnum):
    PENDING = "PENDING"
    RUNNING = "RUNNING"
    DONE = "DONE"
    FAILED = "FAILED"


class Job(UuidPk, CreatedAt, Base):
    """Generic job/outbox row (GR-07). Inserted in the business transaction, run after commit.

    Modules with their own job tables (ai_extraction, matching_run, notification, …; SD ED-03)
    reuse the same claim pattern: FOR UPDATE SKIP LOCKED + a lease (ED-07).
    """

    __tablename__ = "job"
    __table_args__ = (Index("ix_job_due", "status", "run_after"),)

    kind: Mapped[str] = mapped_column(String(60))
    payload: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    status: Mapped[str] = mapped_column(String(10), default=JobStatus.PENDING.value)
    attempts: Mapped[int] = mapped_column(default=0)
    run_after: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    worker_lease_until: Mapped[datetime | None]
    last_error: Mapped[str | None] = mapped_column(Text)
    finished_at: Mapped[datetime | None]
