"""Module 2.3 tables (SD §6): ai_extraction, draft_item, draft_field_hint.

A Draft is an `offer` row with status DRAFT, origin AI and ai_source_id → ai_extraction (2.2).
Extraction states are not donation statuses and are not logged (BR-AIDIE-03).
"""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk


class ExtractionStatus(StrEnum):
    PROCESSING = "PROCESSING"
    COMPLETED = "COMPLETED"
    NO_ITEMS = "NO_ITEMS"
    FAILED = "FAILED"


class FailureCode(StrEnum):
    AI_UNAVAILABLE = "AI_UNAVAILABLE"
    AI_TIMEOUT = "AI_TIMEOUT"
    AI_RESPONSE_INVALID = "AI_RESPONSE_INVALID"
    SAVE_FAILED = "SAVE_FAILED"
    INTERRUPTED = "INTERRUPTED"


class AiExtraction(UuidPk, CreatedAt, Base):
    """One submitted description and its extraction job (claimed by a worker with a lease)."""

    __tablename__ = "ai_extraction"
    __table_args__ = (
        Index("ai_extraction_client_request_uq", "owner_id", "client_request_id", unique=True),  # GR-08
        Index("ix_ai_extraction_owner_created", "owner_id", text("created_at DESC")),
        Index("ix_ai_extraction_processing", "status", "processing_started_at", postgresql_where=text("status = 'PROCESSING'")),
        CheckConstraint("status IN ('PROCESSING','COMPLETED','NO_ITEMS','FAILED')", name="status"),
        CheckConstraint("(status = 'FAILED') = (failure_code IS NOT NULL)", name="failure_only_when_failed"),
        CheckConstraint("failure_code IS NULL OR failure_code IN ('AI_UNAVAILABLE','AI_TIMEOUT','AI_RESPONSE_INVALID','SAVE_FAILED','INTERRUPTED')",
                        name="failure_code"),
        CheckConstraint("char_length(description_text) BETWEEN 1 AND 1000", name="description_length"),
        CheckConstraint("attempts >= 1", name="attempts"),
    )

    owner_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID]
    description_text: Mapped[str] = mapped_column(Text)  # verbatim, never updated (FR-AIDIE-01)
    status: Mapped[str] = mapped_column(String(20), default=ExtractionStatus.PROCESSING.value)
    failure_code: Mapped[str | None] = mapped_column(String(30))
    attempts: Mapped[int] = mapped_column(default=1)
    more_items_found: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    processing_started_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    worker_lease_until: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class DraftItem(Base):
    """A Draft's place in its extraction (position 1–10, in order of appearance)."""

    __tablename__ = "draft_item"
    __table_args__ = (
        UniqueConstraint("extraction_id", "position", name="draft_item_position_uq"),
        CheckConstraint("position BETWEEN 1 AND 10", name="position"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="CASCADE"), primary_key=True)
    extraction_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("ai_extraction.id", ondelete="CASCADE"), index=True)
    position: Mapped[int]


class DraftFieldHint(Base):
    """FR-AIDIE-04: the stored hint of one AI field of a Draft (AI_FILLED / AMBIGUOUS / NOT_STATED)."""

    __tablename__ = "draft_field_hint"
    __table_args__ = (
        CheckConstraint("field IN ('item_name','quantity','unit','category','expiry_date','notes')", name="field"),
        CheckConstraint("hint IN ('AI_FILLED','AMBIGUOUS','NOT_STATED')", name="hint"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="CASCADE"), primary_key=True)
    field: Mapped[str] = mapped_column(String(20), primary_key=True)
    hint: Mapped[str] = mapped_column(String(20))
