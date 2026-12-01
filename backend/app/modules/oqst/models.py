"""Module 2.15 tables (SD §6): tag, tag_assignment, tag_revocation, tag_recommendation, tag_reassessment_run.
Criteria values live in platform_settings (brief C1); Verified is derived and never stored (D-30, C-04)."""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, CreatedAt, UuidPk, utcnow


class TagCode(StrEnum):
    VERIFIED = "VERIFIED"
    HIGHLY_RATED = "HIGHLY_RATED"
    PREMIUM = "PREMIUM"
    TOP_CONTRIBUTOR = "TOP_CONTRIBUTOR"


class TagMode(StrEnum):
    AUTOMATIC = "AUTOMATIC"
    RECOMMENDED = "RECOMMENDED"
    DERIVED = "DERIVED"


class Tag(Base):
    """FR-OQST-01: the definition (names, description, icon, group, applies_to, mode); seeded with the §2.15 table."""

    __tablename__ = "tag"
    __table_args__ = (
        CheckConstraint("code IN ('VERIFIED','HIGHLY_RATED','PREMIUM','TOP_CONTRIBUTOR')", name="code"),
        CheckConstraint("tag_group IN ('QUALITY','CONTRIBUTION')", name="group"),
        CheckConstraint("mode IN ('AUTOMATIC','RECOMMENDED','DERIVED')", name="mode"),
        CheckConstraint("(code = 'VERIFIED') = (mode = 'DERIVED')", name="verified_derived"),
    )

    code: Mapped[str] = mapped_column(String(20), primary_key=True)
    tag_group: Mapped[str] = mapped_column(String(15))
    applies_to: Mapped[list[str]] = mapped_column(ARRAY(String(20)))
    name_en: Mapped[str] = mapped_column(String(60))
    name_ar: Mapped[str] = mapped_column(String(60))
    description_en: Mapped[str] = mapped_column(String(300))
    description_ar: Mapped[str] = mapped_column(String(300))
    icon: Mapped[str] = mapped_column(String(40))
    mode: Mapped[str] = mapped_column(String(15))
    version: Mapped[int] = mapped_column(default=1)
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class TagAssignment(UuidPk, CreatedAt, Base):
    """C3: interval rows; at most one open interval per account and tag."""

    __tablename__ = "tag_assignment"
    __table_args__ = (
        Index("tag_assignment_open_uq", "account_id", "tag_code", unique=True, postgresql_where=text("removed_at IS NULL")),
        CheckConstraint("source IN ('AUTOMATIC','APPROVED')", name="source"),
        CheckConstraint("removed_reason IS NULL OR removed_reason IN ('CRITERIA','REVOKED','APPROVED_REMOVAL')", name="removed_reason"),
        CheckConstraint("(removed_at IS NULL) = (removed_reason IS NULL)", name="removed_pair"),
        CheckConstraint("tag_code <> 'VERIFIED'", name="not_verified"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    tag_code: Mapped[str] = mapped_column(ForeignKey("tag.code", ondelete="RESTRICT"))
    source: Mapped[str] = mapped_column(String(15))
    run_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("tag_reassessment_run.id", ondelete="RESTRICT"))
    decided_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    assigned_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    removed_at: Mapped[datetime | None]
    removed_reason: Mapped[str | None] = mapped_column(String(20))


class TagRevocation(UuidPk, CreatedAt, Base):
    """FR-OQST-06 / D-30: an active revocation (re_enabled_at null) hides Verified and blocks automatic assignment."""

    __tablename__ = "tag_revocation"
    __table_args__ = (
        Index("tag_revocation_active_uq", "account_id", "tag_code", unique=True, postgresql_where=text("re_enabled_at IS NULL")),
        CheckConstraint("char_length(reason) BETWEEN 1 AND 500", name="reason_length"),
        CheckConstraint("(re_enabled_at IS NULL) = (re_enabled_by IS NULL)", name="re_enabled_pair"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    tag_code: Mapped[str] = mapped_column(ForeignKey("tag.code", ondelete="RESTRICT"))
    reason: Mapped[str] = mapped_column(String(500))
    revoked_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    re_enabled_at: Mapped[datetime | None]
    re_enabled_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))


class TagRecommendation(UuidPk, CreatedAt, Base):
    """FR-OQST-03/06: ADD / REMOVE suggestions waiting for an administrator; at most one PENDING per account, tag and action."""

    __tablename__ = "tag_recommendation"
    __table_args__ = (
        Index("tag_recommendation_pending_uq", "account_id", "tag_code", "action", unique=True, postgresql_where=text("status = 'PENDING'")),
        Index("ix_tag_recommendation_status_created", "status", "created_at"),
        CheckConstraint("action IN ('ADD','REMOVE')", name="action"),
        CheckConstraint("status IN ('PENDING','APPROVED','DISMISSED','SUPERSEDED')", name="status"),
        CheckConstraint("(status IN ('APPROVED','DISMISSED')) = (decided_by IS NOT NULL)", name="decided_pair"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    tag_code: Mapped[str] = mapped_column(ForeignKey("tag.code", ondelete="RESTRICT"))
    action: Mapped[str] = mapped_column(String(10))
    status: Mapped[str] = mapped_column(String(15), default="PENDING")
    run_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("tag_reassessment_run.id", ondelete="RESTRICT"))
    decided_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    decided_at: Mapped[datetime | None]


class TagReassessmentRun(UuidPk, CreatedAt, Base):
    """FR-OQST-05 / SD §12.3: one run per period_key (UNIQUE), RUNNING → DONE."""

    __tablename__ = "tag_reassessment_run"
    __table_args__ = (
        Index("tag_reassessment_run_period_uq", "period_key", unique=True),
        CheckConstraint("status IN ('RUNNING','DONE')", name="status"),
    )

    period_key: Mapped[str] = mapped_column(String(12))
    status: Mapped[str] = mapped_column(String(10), default="RUNNING")
    finished_at: Mapped[datetime | None]
    counts: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
