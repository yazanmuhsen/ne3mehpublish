"""Module 2.16 tables (SD §6): opportunity (+ status log, edit), application (+ status log). No participant data (NFR-PRIV-02)."""

from __future__ import annotations

import uuid
from datetime import date as Date
from datetime import datetime
from datetime import time as Time
from enum import StrEnum
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import StatusLogMixin
from app.core.db import Base, CreatedAt, UuidPk, utcnow


class OpportunityStatus(StrEnum):
    OPEN = "OPEN"
    FILLED = "FILLED"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"


class ApplicationStatus(StrEnum):
    PENDING = "PENDING"
    ACCEPTED = "ACCEPTED"
    REJECTED = "REJECTED"
    WITHDRAWN = "WITHDRAWN"
    CANCELLED = "CANCELLED"
    CLOSED = "CLOSED"


class Opportunity(UuidPk, CreatedAt, Base):
    """FR-USVR-01/02/09: one day (D-41), published by an Approved Receiver (D-18)."""

    __tablename__ = "opportunity"
    __table_args__ = (
        Index("opportunity_client_request_uq", "charity_id", "client_request_id", unique=True),
        Index("ix_opportunity_status_date", "status", "date"),
        CheckConstraint("status IN ('OPEN','FILLED','COMPLETED','CANCELLED')", name="status"),
        CheckConstraint("char_length(title) BETWEEN 5 AND 100", name="title_length"),
        CheckConstraint("char_length(activity_description) BETWEEN 1 AND 1000", name="activity_length"),
        CheckConstraint("char_length(responsibilities) BETWEEN 1 AND 1000", name="responsibilities_length"),
        CheckConstraint("volunteers_needed BETWEEN 1 AND 500", name="needed_range"),
        CheckConstraint("end_time > start_time", name="time_order"),
        CheckConstraint("required_skills IS NULL OR char_length(required_skills) <= 300", name="skills_length"),
        CheckConstraint("minimum_age IS NULL OR minimum_age BETWEEN 5 AND 99", name="age_range"),
        CheckConstraint("latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180", name="location_range"),
        CheckConstraint("(status = 'CANCELLED') = (cancel_reason IS NOT NULL)", name="cancel_reason"),
    )

    charity_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    client_request_id: Mapped[uuid.UUID]
    status: Mapped[str] = mapped_column(String(10), default=OpportunityStatus.OPEN.value)
    version: Mapped[int] = mapped_column(default=1)
    title: Mapped[str] = mapped_column(String(100))
    activity_description: Mapped[str] = mapped_column(String(1000))
    responsibilities: Mapped[str] = mapped_column(String(1000))
    volunteers_needed: Mapped[int]
    address_text: Mapped[str] = mapped_column(String(200))
    latitude: Mapped[float]
    longitude: Mapped[float]
    date: Mapped[Date]
    start_time: Mapped[Time]
    end_time: Mapped[Time]
    required_skills: Mapped[str | None] = mapped_column(String(300))
    minimum_age: Mapped[int | None]
    cancel_reason: Mapped[str | None] = mapped_column(String(500))
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class OpportunityStatusLog(StatusLogMixin, Base):
    __tablename__ = "opportunity_status_log"

    opportunity_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("opportunity.id", ondelete="RESTRICT"), index=True)


class OpportunityEdit(UuidPk, CreatedAt, Base):
    """GR-10: every edit keeps the old and new values."""

    __tablename__ = "opportunity_edit"

    opportunity_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("opportunity.id", ondelete="RESTRICT"), index=True)
    actor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    old_values: Mapped[dict[str, Any]] = mapped_column(JSONB)
    new_values: Mapped[dict[str, Any]] = mapped_column(JSONB)


class Application(UuidPk, CreatedAt, Base):
    """FR-USVR-06/07/10: a provider's offer of participants; one per provider per opportunity (06.3)."""

    __tablename__ = "application"
    __table_args__ = (
        Index("application_provider_uq", "opportunity_id", "provider_id", unique=True),
        Index("application_client_request_uq", "provider_id", "client_request_id", unique=True),
        CheckConstraint("status IN ('PENDING','ACCEPTED','REJECTED','WITHDRAWN','CANCELLED','CLOSED')", name="status"),
        CheckConstraint("participant_count BETWEEN 1 AND 500", name="count_range"),
        CheckConstraint("note IS NULL OR char_length(note) <= 500", name="note_length"),
        CheckConstraint("char_length(contact_name) BETWEEN 2 AND 100", name="contact_name_length"),
        CheckConstraint(r"contact_phone ~ '^\+?[0-9]{8,15}$'", name="contact_phone_format"),
        CheckConstraint("declaration_accepted", name="declaration"),
        CheckConstraint("attended_count IS NULL OR (attended_count BETWEEN 0 AND participant_count AND status = 'ACCEPTED')",
                        name="attended_range"),
        CheckConstraint("decision_reason IS NULL OR char_length(decision_reason) <= 500", name="reason_length"),
    )

    opportunity_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("opportunity.id", ondelete="RESTRICT"), index=True)
    provider_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)
    client_request_id: Mapped[uuid.UUID]
    participant_count: Mapped[int]
    note: Mapped[str | None] = mapped_column(String(500))
    contact_name: Mapped[str] = mapped_column(String(100))
    contact_phone: Mapped[str] = mapped_column(String(16))
    declaration_accepted: Mapped[bool]
    status: Mapped[str] = mapped_column(String(10), default=ApplicationStatus.PENDING.value)
    decision_reason: Mapped[str | None] = mapped_column(String(500))
    attended_count: Mapped[int | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class ApplicationStatusLog(StatusLogMixin, Base):
    __tablename__ = "application_status_log"

    application_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("application.id", ondelete="RESTRICT"), index=True)

