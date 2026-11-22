"""Module 2.1 tables: ProfileChangeRequest, PasswordResetToken, rate-limit counters.
(Account and AccountStatusLog live in app.core.auth.models.)"""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, PrimaryKeyConstraint, String, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, CreatedAt, UuidPk


class ChangeRequestStatus(StrEnum):
    PENDING = "PENDING"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    CANCELLED = "CANCELLED"


class ProfileChangeRequest(UuidPk, CreatedAt, Base):
    """BR-OVAM-12: a name / registration-number change of an Approved organization."""

    __tablename__ = "profile_change_request"
    __table_args__ = (
        Index("pcr_one_pending_uq", "account_id", unique=True, postgresql_where=text("status = 'PENDING'")),
        Index("ix_profile_change_request_status", "status"),
        CheckConstraint("status IN ('PENDING','APPROVED','REJECTED','CANCELLED')", name="status"),
        CheckConstraint("requested_name IS NOT NULL OR requested_registration_number IS NOT NULL", name="something_requested"),
        CheckConstraint("requested_registration_number IS NULL OR document_file_id IS NOT NULL", name="document_with_number"),
        CheckConstraint("status <> 'REJECTED' OR reason IS NOT NULL", name="reject_reason"),
        CheckConstraint(
            "(status = 'PENDING') = (decided_at IS NULL) AND (status = 'PENDING') = (decided_by_type IS NULL)",
            name="decided",
        ),
        CheckConstraint(
            "decided_by_type IS NULL OR decided_by_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="decided_by_type"
        ),
        # SYSTEM has no id; ADMIN and ORGANIZATION do (GR-10, BR-OVAM-12.6).
        CheckConstraint("decided_by_type IS NULL OR (decided_by_type = 'SYSTEM') = (decided_by_id IS NULL)", name="decided_by"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    # The values in force when the request was made (shown for decided requests).
    current_name: Mapped[str] = mapped_column(String(100))
    current_registration_number: Mapped[str | None] = mapped_column(String(50))
    requested_name: Mapped[str | None] = mapped_column(String(100))
    requested_registration_number: Mapped[str | None] = mapped_column(String(50))
    document_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("stored_file.id", ondelete="RESTRICT"))
    status: Mapped[str] = mapped_column(String(10), default=ChangeRequestStatus.PENDING.value)
    reason: Mapped[str | None] = mapped_column(String(500))
    decided_at: Mapped[datetime | None]
    decided_by_type: Mapped[str | None] = mapped_column(String(20))
    decided_by_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))


class PasswordResetToken(UuidPk, CreatedAt, Base):
    """BR-OVAM-05.5: single-use, stored hashed; a newer request invalidates older ones."""

    __tablename__ = "password_reset_token"
    __table_args__ = (Index("ix_password_reset_token_account_id", "account_id"),)

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    expires_at: Mapped[datetime]
    used_at: Mapped[datetime | None]
    invalidated_at: Mapped[datetime | None]


class RateLimitCounter(Base):
    """SD ED-13: requests per key per minute window on the public endpoints."""

    __tablename__ = "rate_limit_counter"
    __table_args__ = (PrimaryKeyConstraint("key", "window_start", name="pk_rate_limit_counter"),)

    key: Mapped[str] = mapped_column(String(300))
    window_start: Mapped[datetime]
    count: Mapped[int] = mapped_column(default=0)
