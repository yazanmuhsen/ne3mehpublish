"""Module 2.14 table (SD §6): placement. Rankings are computed at read time and never stored."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, CreatedAt, UuidPk, utcnow


class PlacementLabel(StrEnum):
    FEATURED = "FEATURED"
    SPONSORED = "SPONSORED"


class Placement(UuidPk, CreatedAt, Base):
    """FR-ORA-03/06 (D-31): Featured or Sponsored, a date range, at most `max_active_placements` per day; removal is soft (GR-11).
    Active (GR-09) = not removed and start_date ≤ today ≤ end_date (Asia/Amman); never paid (P1)."""

    __tablename__ = "placement"
    __table_args__ = (
        Index("ix_placement_dates", "start_date", "end_date"),
        CheckConstraint("label IN ('FEATURED','SPONSORED')", name="label"),
        CheckConstraint("end_date >= start_date", name="date_order"),
        CheckConstraint("(removed_at IS NULL) = (removed_by IS NULL)", name="removed_pair"),
    )

    organization_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    label: Mapped[str] = mapped_column(String(10))
    start_date: Mapped[date]
    end_date: Mapped[date]
    version: Mapped[int] = mapped_column(default=1)
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    removed_at: Mapped[datetime | None]
    removed_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
