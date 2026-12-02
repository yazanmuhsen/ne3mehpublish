"""Module 2.11 table (SD §6): report_note — internal, append-only notes on a report (FR-AM-03)."""

from __future__ import annotations

import uuid

from sqlalchemy import CheckConstraint, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, CreatedAt, UuidPk


class ReportNote(UuidPk, CreatedAt, Base):
    __tablename__ = "report_note"
    __table_args__ = (CheckConstraint("char_length(body) BETWEEN 1 AND 1000", name="body_length"),)

    report_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("report.id", ondelete="RESTRICT"), index=True)
    admin_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    body: Mapped[str] = mapped_column(String(1000))
