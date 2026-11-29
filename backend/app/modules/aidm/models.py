"""Module 2.5 tables (SD §6): donation_match, match_status_log, matching_run, deferred_pair,
matching_retry_state. matching_settings / matching_setting_log live in app.core.settings (0001).

One donation_match row is both the proposal and the confirmed match (D-19). The database enforces one
open-or-confirmed match per pair, one CONFIRMED per offer and an offer confirmed at most once.
"""

from __future__ import annotations

import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, Numeric, SmallInteger, String, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import StatusLogMixin
from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk, Versioned


class MatchStatus(StrEnum):
    PENDING = "PENDING"
    DONOR_ACCEPTED = "DONOR_ACCEPTED"
    RECEIVER_ACCEPTED = "RECEIVER_ACCEPTED"
    CONFIRMED = "CONFIRMED"
    COMPLETED = "COMPLETED"
    REJECTED = "REJECTED"
    EXPIRED = "EXPIRED"
    CANCELLED = "CANCELLED"


OPEN_STATUSES = (MatchStatus.PENDING.value, MatchStatus.DONOR_ACCEPTED.value, MatchStatus.RECEIVER_ACCEPTED.value)
BLOCKING_STATUSES = (MatchStatus.REJECTED.value, MatchStatus.EXPIRED.value)  # the pair is never proposed again


class CancelReason(StrEnum):
    OFFER_EDITED = "OFFER_EDITED"
    OFFER_CANCELLED = "OFFER_CANCELLED"
    OFFER_EXPIRED = "OFFER_EXPIRED"
    REQUEST_EDITED = "REQUEST_EDITED"
    REQUEST_CLOSED = "REQUEST_CLOSED"
    REQUEST_EXPIRED = "REQUEST_EXPIRED"
    ACCOUNT_RESTRICTED = "ACCOUNT_RESTRICTED"
    COMPETING_OFFER_MATCHED = "COMPETING_OFFER_MATCHED"
    REQUEST_FULLY_COVERED = "REQUEST_FULLY_COVERED"
    COLLECTION_WINDOW_ENDED = "COLLECTION_WINDOW_ENDED"
    CANCELLED_BY_DONOR = "CANCELLED_BY_DONOR"
    CANCELLED_BY_ADMIN = "CANCELLED_BY_ADMIN"


class QuantityFit(StrEnum):
    PARTIAL = "PARTIAL"
    FULL = "FULL"
    OVERSIZED = "OVERSIZED"
    DIFFERENT_UNIT = "DIFFERENT_UNIT"


class SuitabilitySource(StrEnum):
    AI = "AI"
    CATEGORY_ONLY = "CATEGORY_ONLY"
    FALLBACK = "FALLBACK"


class MatchEvent(StrEnum):
    PROPOSED = "PROPOSED"
    DONOR_ACCEPTED = "DONOR_ACCEPTED"
    RECEIVER_ACCEPTED = "RECEIVER_ACCEPTED"
    CONFIRMED = "CONFIRMED"
    REJECTED = "REJECTED"
    EXPIRED = "EXPIRED"
    CANCELLED = "CANCELLED"
    COMPLETED = "COMPLETED"


class ExplanationStatus(StrEnum):
    PENDING = "PENDING"  # the explanation job has not run yet (template shown meanwhile)
    DONE = "DONE"


def _in(values: tuple[str, ...] | list[str]) -> str:
    return "(" + ",".join(f"'{v}'" for v in values) + ")"


_STATUSES = _in([s.value for s in MatchStatus])
_REASONS = _in([r.value for r in CancelReason])
_OPEN_OR_CONFIRMED = _in([*OPEN_STATUSES, MatchStatus.CONFIRMED.value])


class DonationMatch(UuidPk, CreatedAt, Versioned, Base):
    """FR-AIDM-01…07: the proposal and, once both accept, the confirmed match (the donation)."""

    __tablename__ = "donation_match"
    __table_args__ = (
        Index("match_pair_open_uq", "offer_id", "request_id", unique=True, postgresql_where=text(f"status IN {_OPEN_OR_CONFIRMED}")),
        Index("match_offer_confirmed_uq", "offer_id", unique=True, postgresql_where=text("status = 'CONFIRMED'")),
        Index("match_offer_ever_confirmed_uq", "offer_id", unique=True, postgresql_where=text("confirmed_at IS NOT NULL")),
        Index("ix_match_donor_created", "donor_id", text("created_at DESC")),
        Index("ix_match_receiver_created", "receiver_id", text("created_at DESC")),
        Index("ix_match_request", "request_id"),
        Index("ix_match_open_closing", "status", "expires_at", postgresql_where=text(f"status IN {_in(OPEN_STATUSES)}")),
        CheckConstraint(f"status IN {_STATUSES}", name="status"),
        CheckConstraint(f"cancel_reason IS NULL OR cancel_reason IN {_REASONS}", name="cancel_reason"),
        CheckConstraint("(status = 'CANCELLED') = (cancel_reason IS NOT NULL)", name="cancel_reason_when_cancelled"),
        CheckConstraint(
            "NOT (status = 'CANCELLED' AND confirmed_at IS NOT NULL) OR cancel_reason IN ('CANCELLED_BY_DONOR','CANCELLED_BY_ADMIN')",
            name="post_confirm_cancel_reason",
        ),
        CheckConstraint("status NOT IN ('CONFIRMED','COMPLETED') OR (confirmed_at IS NOT NULL AND counted_quantity IS NOT NULL)",
                        name="confirmed_fields"),
        CheckConstraint("score >= 0 AND score <= 100", name="score_range"),
        CheckConstraint("comp_s BETWEEN 0 AND 1 AND comp_q BETWEEN 0 AND 1 AND comp_l BETWEEN 0 AND 1 "
                        "AND comp_a BETWEEN 0 AND 1 AND comp_u BETWEEN 0 AND 1", name="components_range"),
        CheckConstraint("w_s + w_q + w_l + w_a + w_u = 100", name="weights_total"),
        CheckConstraint("quantity_fit IN ('PARTIAL','FULL','OVERSIZED','DIFFERENT_UNIT')", name="quantity_fit"),
        CheckConstraint("suitability_source IN ('AI','CATEGORY_ONLY','FALLBACK')", name="suitability_source"),
        CheckConstraint("explanation_source IN ('AI','TEMPLATE')", name="explanation_source"),
        CheckConstraint("explanation_status IN ('PENDING','DONE')", name="explanation_status"),
        CheckConstraint("counted_quantity IS NULL OR counted_quantity >= 0", name="counted"),
        CheckConstraint("donor_id <> receiver_id", name="two_parties"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"))
    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"))
    donor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    receiver_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    status: Mapped[str] = mapped_column(String(20), default=MatchStatus.PENDING.value)
    cancel_reason: Mapped[str | None] = mapped_column(String(30))
    reject_reason: Mapped[str | None] = mapped_column(String(500))
    donor_accepted_at: Mapped[datetime | None]
    receiver_accepted_at: Mapped[datetime | None]
    # The stored score breakdown (FR-AIDM-03): every input used.
    score: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    comp_s: Mapped[Decimal] = mapped_column(Numeric(5, 4))
    comp_q: Mapped[Decimal] = mapped_column(Numeric(5, 4))
    comp_l: Mapped[Decimal] = mapped_column(Numeric(5, 4))
    comp_a: Mapped[Decimal] = mapped_column(Numeric(5, 4))
    comp_u: Mapped[Decimal] = mapped_column(Numeric(5, 4))
    w_s: Mapped[int] = mapped_column(SmallInteger)
    w_q: Mapped[int] = mapped_column(SmallInteger)
    w_l: Mapped[int] = mapped_column(SmallInteger)
    w_a: Mapped[int] = mapped_column(SmallInteger)
    w_u: Mapped[int] = mapped_column(SmallInteger)
    min_score_used: Mapped[int] = mapped_column(SmallInteger)
    quantity_fit: Mapped[str] = mapped_column(String(20))
    suitability_source: Mapped[str] = mapped_column(String(20))
    ai_reason: Mapped[str | None] = mapped_column(String(200))  # administrators only
    distance_km: Mapped[Decimal] = mapped_column(Numeric(7, 2))
    offer_version_used: Mapped[int]
    request_version_used: Mapped[int]
    remaining_used: Mapped[Decimal] = mapped_column(Numeric(8, 2))
    best_overlap_date: Mapped[date]
    best_overlap_start: Mapped[time]
    best_overlap_end: Mapped[time]
    best_overlap_minutes: Mapped[int]
    viable_until: Mapped[datetime]
    expires_at: Mapped[datetime]
    confirmed_at: Mapped[datetime | None]
    counted_quantity: Mapped[Decimal | None] = mapped_column(Numeric(8, 2))
    explanation_source: Mapped[str] = mapped_column(String(10), default="TEMPLATE")
    explanation_status: Mapped[str] = mapped_column(String(10), default=ExplanationStatus.PENDING.value)
    explanation_en: Mapped[str | None] = mapped_column(String(300))
    explanation_ar: Mapped[str | None] = mapped_column(String(300))
    run_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("matching_run.id", ondelete="SET NULL"))
    closed_at: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class MatchStatusLog(StatusLogMixin, Base):
    """GR-10: every match status change, append-only, with the cancel reason."""

    __tablename__ = "match_status_log"

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"), index=True)
    cancel_reason: Mapped[str | None] = mapped_column(String(30))


class RunKind(StrEnum):
    OFFER = "OFFER"  # TR1–TR3
    REQUEST = "REQUEST"  # TR4–TR7
    ACCOUNT = "ACCOUNT"  # TR8
    RETRY = "RETRY"  # TR9 (deferred pairs)


class RunStatus(StrEnum):
    QUEUED = "QUEUED"
    RUNNING = "RUNNING"
    DONE = "DONE"
    FAILED = "FAILED"


class MatchingRun(UuidPk, CreatedAt, Base):
    """A background matching run (FR-AIDM-01), written in the triggering transaction (P8)."""

    __tablename__ = "matching_run"
    __table_args__ = (
        Index("matching_run_queued_uq", "kind", "target_id", unique=True, postgresql_where=text("status = 'QUEUED'")),
        Index("ix_matching_run_due", "status", "created_at", postgresql_where=text("status IN ('QUEUED','RUNNING')")),
        CheckConstraint("kind IN ('OFFER','REQUEST','ACCOUNT','RETRY')", name="kind"),
        CheckConstraint("status IN ('QUEUED','RUNNING','DONE','FAILED')", name="status"),
        CheckConstraint("kind = 'RETRY' OR target_id IS NOT NULL", name="target"),
        CheckConstraint("attempts >= 0", name="attempts"),
    )

    kind: Mapped[str] = mapped_column(String(10))
    target_id: Mapped[uuid.UUID | None]
    status: Mapped[str] = mapped_column(String(10), default=RunStatus.QUEUED.value)
    attempts: Mapped[int] = mapped_column(default=0)
    lease_until: Mapped[datetime | None]
    settings_version: Mapped[int | None]
    started_at: Mapped[datetime | None]
    finished_at: Mapped[datetime | None]
    proposals_created: Mapped[int] = mapped_column(default=0)
    last_error: Mapped[str | None] = mapped_column(String(500))


class DeferredStatus(StrEnum):
    PENDING = "PENDING"
    RESOLVED_PROPOSED = "RESOLVED_PROPOSED"
    RESOLVED_NO_MATCH = "RESOLVED_NO_MATCH"
    RESOLVED_FALLBACK = "RESOLVED_FALLBACK"
    INELIGIBLE = "INELIGIBLE"


class DeferredPair(UuidPk, CreatedAt, Base):
    """BR-AIDM-30: a pair that reaches the minimum only with S = 1, waiting for the AI."""

    __tablename__ = "deferred_pair"
    __table_args__ = (
        Index("deferred_pair_pending_uq", "offer_id", "request_id", unique=True, postgresql_where=text("status = 'PENDING'")),
        Index("ix_deferred_pair_due", "next_try_at", postgresql_where=text("status = 'PENDING'")),
        CheckConstraint("status IN ('PENDING','RESOLVED_PROPOSED','RESOLVED_NO_MATCH','RESOLVED_FALLBACK','INELIGIBLE')", name="status"),
        CheckConstraint("invalid_attempts BETWEEN 0 AND 3", name="invalid_attempts"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"))
    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"))
    status: Mapped[str] = mapped_column(String(20), default=DeferredStatus.PENDING.value)
    invalid_attempts: Mapped[int] = mapped_column(default=0)
    next_try_at: Mapped[datetime | None]  # null = waits for the AI to come back (global wait)
    resolved_at: Mapped[datetime | None]
    match_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("donation_match.id", ondelete="SET NULL"))


class MatchingRetryState(Base):
    """BR-AIDM-30: one row — is the AI available, and when is the next availability check."""

    __tablename__ = "matching_retry_state"
    __table_args__ = (
        CheckConstraint("id = 1", name="single_row"),
        CheckConstraint("wait_step BETWEEN 0 AND 4", name="wait_step"),
    )

    id: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    ai_available: Mapped[bool] = mapped_column(default=True)
    wait_step: Mapped[int] = mapped_column(SmallInteger, default=0)  # index into 5, 10, 20, 40, 60 min
    next_check_at: Mapped[datetime | None]
    last_check_at: Mapped[datetime | None]
    down_since: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
