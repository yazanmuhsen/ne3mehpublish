"""Module 2.7 tables (SD §6): handoff_confirmation, donation_progress, donation_outcome.

All hang off the donation (a donation_match with confirmed_at, D-19). Confirmations and outcomes are
append-only: each party answers once (UNIQUE match + side) and each donation has one outcome.
"""

from __future__ import annotations

import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Numeric, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk


class Answer(StrEnum):
    HANDED_OVER = "HANDED_OVER"
    RECEIVED = "RECEIVED"
    DID_NOT_HAPPEN = "DID_NOT_HAPPEN"


class Route(StrEnum):
    CONFIRMATION_TIMEOUT = "CONFIRMATION_TIMEOUT"
    DID_NOT_HAPPEN = "DID_NOT_HAPPEN"
    CONFLICT = "CONFLICT"
    NO_CONFIRMATION_AFTER_AGREED_TIME = "NO_CONFIRMATION_AFTER_AGREED_TIME"
    NO_ARRANGEMENT = "NO_ARRANGEMENT"
    ADMIN_REPORT = "ADMIN_REPORT"


class Outcome(StrEnum):
    COMPLETED = "COMPLETED"
    FAILED_COLLECTION = "FAILED_COLLECTION"
    CANCELLED = "CANCELLED"


class HandoffConfirmation(UuidPk, CreatedAt, Base):
    """FR-THC-04: one answer per side per donation, never changed."""

    __tablename__ = "handoff_confirmation"
    __table_args__ = (
        UniqueConstraint("match_id", "side", name="handoff_confirmation_side_uq"),
        CheckConstraint("side IN ('DONOR','RECEIVER')", name="side"),
        CheckConstraint("(side = 'DONOR' AND answer IN ('HANDED_OVER','DID_NOT_HAPPEN')) OR "
                        "(side = 'RECEIVER' AND answer IN ('RECEIVED','DID_NOT_HAPPEN'))", name="side_answer"),
        CheckConstraint("(answer = 'RECEIVED') = (received_quantity IS NOT NULL)", name="received_quantity"),
        CheckConstraint("received_quantity IS NULL OR received_quantity > 0", name="received_positive"),
        CheckConstraint("answer <> 'DID_NOT_HAPPEN' OR reason IS NOT NULL", name="reason_when_negative"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), index=True)
    side: Mapped[str] = mapped_column(String(10))
    answer: Mapped[str] = mapped_column(String(20))
    received_quantity: Mapped[Decimal | None] = mapped_column(Numeric(8, 2))
    note: Mapped[str | None] = mapped_column(String(500))
    reason: Mapped[str | None] = mapped_column(String(500))
    actor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))


class DonationProgress(Base):
    """Handoff timers and the Under Review episode (SD §7.6); idempotent through the *_sent_for keys."""

    __tablename__ = "donation_progress"
    __table_args__ = (
        CheckConstraint("under_review_route IS NULL OR under_review_route IN ('CONFIRMATION_TIMEOUT','DID_NOT_HAPPEN','CONFLICT',"
                        "'NO_CONFIRMATION_AFTER_AGREED_TIME','NO_ARRANGEMENT','ADMIN_REPORT')", name="route"),
        CheckConstraint("(under_review_since IS NULL) = (under_review_route IS NULL)", name="episode"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), primary_key=True)
    first_confirmation_at: Mapped[datetime | None]
    review_deadline_at: Mapped[datetime | None]
    confirmation_reminder_sent_at: Mapped[datetime | None]
    reminder_24_sent_for: Mapped[datetime | None]  # the agreed instant the 24 h reminder was sent for
    reminder_2_sent_for: Mapped[datetime | None]
    confirm_donor_sent_for: Mapped[datetime | None]  # CONFIRM_HANDOFF per side, per agreed instant
    confirm_receiver_sent_for: Mapped[datetime | None]
    under_review_since: Mapped[datetime | None]
    under_review_route: Mapped[str | None] = mapped_column(String(40))
    # 2.11 C7: the timer settings in force when the donation was confirmed (null for older donations → current settings)
    cfg_reminder_first_hours: Mapped[int | None]
    cfg_reminder_second_hours: Mapped[int | None]
    cfg_confirmation_reminder_hours: Mapped[int | None]
    cfg_under_review_limit_hours: Mapped[int | None]
    cfg_no_confirmation_hours: Mapped[int | None]
    cfg_no_arrangement_hours: Mapped[int | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class DonationOutcome(CreatedAt, Base):
    """FR-THC-05: one outcome per donation, with reason, actor and time."""

    __tablename__ = "donation_outcome"
    __table_args__ = (
        CheckConstraint("outcome IN ('COMPLETED','FAILED_COLLECTION','CANCELLED')", name="outcome"),
        CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="actor_type"),
        CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name="actor"),
        CheckConstraint("outcome <> 'FAILED_COLLECTION' OR reason IS NOT NULL", name="failed_reason"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), primary_key=True)
    outcome: Mapped[str] = mapped_column(String(20))
    reason: Mapped[str | None] = mapped_column(String(500))
    actor_type: Mapped[str] = mapped_column(String(20))
    actor_id: Mapped[uuid.UUID | None]
