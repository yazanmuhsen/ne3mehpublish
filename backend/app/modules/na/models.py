"""Module 2.8 tables (SD §6, ED-03, ED-04, ED-12): notification (in-app record + push outbox),
email_outbox, device_token."""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, UniqueConstraint, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk


class DeliveryStatus(StrEnum):
    PENDING = "PENDING"
    SENT = "SENT"
    FAILED = "FAILED"
    SKIPPED = "SKIPPED"


class Platform(StrEnum):
    ANDROID = "ANDROID"
    IOS = "IOS"


_STATUSES = "('PENDING','SENT','FAILED','SKIPPED')"


class Notification(UuidPk, CreatedAt, Base):
    """One in-app notification of one recipient (FR-NA-05) and its push delivery state (PFR-NA-01).
    Kept as the in-app history (GR-11)."""

    __tablename__ = "notification"
    __table_args__ = (
        UniqueConstraint("recipient_id", "dedupe_key", name="uq_notification_recipient_dedupe"),  # ED-12
        Index("ix_notification_center", "recipient_id", text("created_at DESC"), text("id DESC")),
        Index("ix_notification_unread", "recipient_id", postgresql_where=text("read_at IS NULL")),
        Index("ix_notification_push_due", "push_next_at", postgresql_where=text("push_status = 'PENDING'")),
        CheckConstraint(f"push_status IN {_STATUSES}", name="push_status"),
        CheckConstraint("push_attempts >= 0", name="push_attempts"),
        CheckConstraint("(target_type IS NULL) = (target_id IS NULL)", name="target_pair"),
    )

    recipient_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    event_code: Mapped[str] = mapped_column(String(60))
    params: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    target_type: Mapped[str | None] = mapped_column(String(40))
    target_id: Mapped[uuid.UUID | None]
    dedupe_key: Mapped[str] = mapped_column(String(300))
    read_at: Mapped[datetime | None]
    push_status: Mapped[str] = mapped_column(String(10), default=DeliveryStatus.PENDING.value)
    push_attempts: Mapped[int] = mapped_column(default=0)
    push_next_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    push_lease_until: Mapped[datetime | None]
    push_last_error: Mapped[str | None] = mapped_column(Text)
    push_sent_at: Mapped[datetime | None]


class EmailOutbox(UuidPk, CreatedAt, Base):
    """Account emails and password reset only (GR-15). A job row: purged 30 days after it finished."""

    __tablename__ = "email_outbox"
    __table_args__ = (
        Index("ix_email_outbox_due", "next_attempt_at", postgresql_where=text("status = 'PENDING'")),
        CheckConstraint(f"status IN {_STATUSES}", name="status"),
        CheckConstraint("attempts >= 0", name="attempts"),
        CheckConstraint("(status = 'PENDING') = (finished_at IS NULL)", name="finished"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    event_code: Mapped[str] = mapped_column(String(60))
    params: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    dedupe_key: Mapped[str] = mapped_column(String(300), unique=True)  # ED-12
    status: Mapped[str] = mapped_column(String(10), default=DeliveryStatus.PENDING.value)
    attempts: Mapped[int] = mapped_column(default=0)
    next_attempt_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    lease_until: Mapped[datetime | None]
    last_error: Mapped[str | None] = mapped_column(Text)
    sent_at: Mapped[datetime | None]
    finished_at: Mapped[datetime | None]


class DeviceToken(UuidPk, CreatedAt, Base):
    """A push token of one device (PFR-NA-01, Q-15). Belongs to the account; one current account per token."""

    __tablename__ = "device_token"
    __table_args__ = (
        Index("ix_device_token_account", "account_id"),
        CheckConstraint("platform IN ('ANDROID','IOS')", name="platform"),
        CheckConstraint("char_length(token) BETWEEN 10 AND 4096", name="token_length"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    token: Mapped[str] = mapped_column(Text)
    # A unique index cannot hold 4096-character values; the SHA-256 of the token is unique instead.
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    platform: Mapped[str] = mapped_column(String(10))
    session_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("auth_session.id", ondelete="SET NULL"))
    last_registered_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
