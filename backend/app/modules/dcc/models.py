"""Module 2.6 tables (SD §6): message, arrangement, arrangement_log, handoff_contact, report, report_status_log.

A donation is a donation_match row with confirmed_at (D-19); everything here hangs off its id.
Messages and logs are append-only (FR-DCC-05, GR-10).
"""

from __future__ import annotations

import uuid
from datetime import date, datetime, time
from enum import StrEnum
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import StatusLogMixin
from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk


class TransportMethod(StrEnum):
    DONOR_DELIVERS = "DONOR_DELIVERS"
    CHARITY_COLLECTS = "CHARITY_COLLECTS"
    OTHER = "OTHER"


class ArrangementStatus(StrEnum):
    PROPOSED = "PROPOSED"
    AGREED = "AGREED"
    REJECTED = "REJECTED"


class Side(StrEnum):
    DONOR = "DONOR"
    RECEIVER = "RECEIVER"


class ProblemType(StrEnum):
    NO_SHOW = "NO_SHOW"
    ITEM_MISMATCH = "ITEM_MISMATCH"
    QUALITY_ISSUE = "QUALITY_ISSUE"
    CONDUCT = "CONDUCT"
    OTHER = "OTHER"


class ReportStatus(StrEnum):
    OPEN = "OPEN"
    UNDER_INVESTIGATION = "UNDER_INVESTIGATION"
    RESOLVED = "RESOLVED"


class Message(UuidPk, CreatedAt, Base):
    """FR-DCC-01/05: one plain-text message in a donation's conversation; never edited or deleted."""

    __tablename__ = "message"
    __table_args__ = (
        Index("message_client_request_uq", "sender_id", "client_request_id", unique=True),
        Index("ix_message_match_created", "match_id", "created_at"),
        CheckConstraint("sender_type IN ('ORGANIZATION','ADMIN')", name="sender_type"),
        CheckConstraint("char_length(body) BETWEEN 1 AND 1000", name="body_length"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"))
    sender_type: Mapped[str] = mapped_column(String(20))
    sender_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID]
    body: Mapped[str] = mapped_column(Text)


class Arrangement(Base):
    """FR-DCC-02/04: the current proposal (p_*) and the last agreed values (agreed_*), one row per donation."""

    __tablename__ = "arrangement"
    __table_args__ = (
        CheckConstraint("status IN ('PROPOSED','AGREED','REJECTED')", name="status"),
        CheckConstraint("proposed_by_side IN ('DONOR','RECEIVER')", name="proposed_by_side"),
        CheckConstraint("p_method IN ('DONOR_DELIVERS','CHARITY_COLLECTS','OTHER')", name="p_method"),
        CheckConstraint("agreed_method IS NULL OR agreed_method IN ('DONOR_DELIVERS','CHARITY_COLLECTS','OTHER')", name="agreed_method"),
        CheckConstraint("(agreed_method IS NULL) = (agreed_at IS NULL)", name="agreed_together"),
        CheckConstraint("status <> 'AGREED' OR agreed_at IS NOT NULL", name="agreed_values"),
        CheckConstraint("version >= 1", name="version"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), primary_key=True)
    status: Mapped[str] = mapped_column(String(10))
    version: Mapped[int]
    proposed_by_side: Mapped[str] = mapped_column(String(10))
    proposed_by_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    p_method: Mapped[str] = mapped_column(String(20))
    p_date: Mapped[date]
    p_time: Mapped[time]
    p_location: Mapped[str] = mapped_column(String(200))
    p_notes: Mapped[str | None] = mapped_column(String(500))
    agreed_method: Mapped[str | None] = mapped_column(String(20))
    agreed_date: Mapped[date | None]
    agreed_time: Mapped[time | None]
    agreed_location: Mapped[str | None] = mapped_column(String(200))
    agreed_notes: Mapped[str | None] = mapped_column(String(500))
    agreed_at: Mapped[datetime | None]
    reject_reason: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class ArrangementLog(UuidPk, CreatedAt, Base):
    """FR-DCC-04 / FR-THC-03.2: every proposal, acceptance, rejection and contact change, append-only."""

    __tablename__ = "arrangement_log"
    __table_args__ = (
        CheckConstraint("event IN ('PROPOSED','CHANGED','AGREED','REJECTED','CONTACT_SET')", name="event"),
        CheckConstraint("side IN ('DONOR','RECEIVER')", name="side"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), index=True)
    event: Mapped[str] = mapped_column(String(20))
    side: Mapped[str] = mapped_column(String(10))
    actor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    version_after: Mapped[int | None]
    old_values: Mapped[Any] = mapped_column(JSONB, nullable=True)
    new_values: Mapped[Any] = mapped_column(JSONB, nullable=True)
    reason: Mapped[str | None] = mapped_column(String(500))


class HandoffContact(Base):
    """FR-DCC-03 / D-22: each party's handoff contact for one donation (a driver goes here, P4)."""

    __tablename__ = "handoff_contact"
    __table_args__ = (
        CheckConstraint("side IN ('DONOR','RECEIVER')", name="side"),
        CheckConstraint("char_length(name) BETWEEN 2 AND 100", name="name_length"),
        CheckConstraint("phone ~ '^\\+?[0-9]{8,15}$'", name="phone_format"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), primary_key=True)
    side: Mapped[str] = mapped_column(String(10), primary_key=True)
    name: Mapped[str] = mapped_column(String(100))
    phone: Mapped[str] = mapped_column(String(16))
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class Report(UuidPk, CreatedAt, Base):
    """FR-DCC-06 / D-26: one report table for donation (2.6) and review (2.13) reports; the queue is 2.11."""

    __tablename__ = "report"
    __table_args__ = (
        Index("report_client_request_uq", "reporter_id", "client_request_id", unique=True),
        Index("report_open_donation_uq", "match_id", "reporter_id", unique=True,
              postgresql_where=text("type = 'DONATION' AND status <> 'RESOLVED'")),
        # 2.13: one unresolved report per reporter per review (SD §6 report_open_*_uq)
        Index("report_open_review_uq", "review_id", "reporter_id", unique=True,
              postgresql_where=text("type = 'REVIEW' AND status <> 'RESOLVED'")),
        Index("ix_report_status_created", "status", "created_at"),
        CheckConstraint("type IN ('DONATION','REVIEW')", name="type"),
        CheckConstraint("status IN ('OPEN','UNDER_INVESTIGATION','RESOLVED')", name="status"),
        CheckConstraint("type <> 'DONATION' OR (match_id IS NOT NULL AND problem_type IS NOT NULL)", name="donation_shape"),
        CheckConstraint("problem_type IS NULL OR problem_type IN ('NO_SHOW','ITEM_MISMATCH','QUALITY_ISSUE','CONDUCT','OTHER')",
                        name="problem_type"),
        CheckConstraint("type <> 'REVIEW' OR (review_id IS NOT NULL AND match_id IS NULL AND problem_type IS NULL)", name="review_shape"),
        # DONATION 10–1000 (2.6); REVIEW reason 1–500 (FR-ORR-07)
        CheckConstraint("(type = 'DONATION' AND char_length(description) BETWEEN 10 AND 1000) "
                        "OR (type = 'REVIEW' AND char_length(description) BETWEEN 1 AND 500)", name="description_length"),
        CheckConstraint("(status = 'RESOLVED') = (resolved_at IS NOT NULL)", name="resolved_at"),
    )

    type: Mapped[str] = mapped_column(String(10))
    match_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"))
    review_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("review.id", ondelete="RESTRICT"))  # 2.13
    reporter_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID]
    problem_type: Mapped[str | None] = mapped_column(String(20))
    description: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default=ReportStatus.OPEN.value)
    resolution: Mapped[str | None] = mapped_column(String(1000))
    resolved_at: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class ReportStatusLog(StatusLogMixin, Base):
    __tablename__ = "report_status_log"

    report_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("report.id", ondelete="RESTRICT"), index=True)
