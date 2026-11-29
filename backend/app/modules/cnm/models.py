"""Module 2.4 tables (SD §6): request, request_window, request_status_log, request_edit,
request_edit_change and request_match_entry (the quantity ledger, I2/I3/I4)."""

from __future__ import annotations

import uuid
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, Numeric, String, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import EditChangeMixin, StatusLogMixin
from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk, Versioned


class RequestStatus(StrEnum):
    OPEN = "OPEN"
    MATCHED = "MATCHED"
    FULFILLED = "FULFILLED"
    CLOSED = "CLOSED"
    EXPIRED = "EXPIRED"


FINAL_STATUSES = frozenset({RequestStatus.FULFILLED, RequestStatus.CLOSED, RequestStatus.EXPIRED})


class Urgency(StrEnum):
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"


class RequestEvent(StrEnum):
    CREATED = "CREATED"  # T1
    FULLY_MATCHED = "FULLY_MATCHED"  # T2
    QUANTITY_EDITED_TO_MATCHED = "QUANTITY_EDITED_TO_MATCHED"  # T3
    RELEASED_REOPENED = "RELEASED_REOPENED"  # T4
    FULFILLED = "FULFILLED"  # T5
    CLOSED = "CLOSED"  # T6 / T7
    EXPIRED = "EXPIRED"  # T8


class EntryState(StrEnum):
    CONFIRMED = "CONFIRMED"
    COMPLETED = "COMPLETED"
    RELEASED = "RELEASED"


_STATUSES = "('OPEN','MATCHED','FULFILLED','CLOSED','EXPIRED')"
_CATEGORIES = "('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE','CLOTHING','CLEANING_SUPPLIES','FURNITURE','SCHOOL_SUPPLIES','HYGIENE_PRODUCTS','OTHER')"
_UNITS = "('KG','PIECES','BOXES','LITRES')"


class Request(UuidPk, CreatedAt, Versioned, Base):
    """One item requested by an Approved Receiver (FR-CNM-01..06). remaining = quantity − matched."""

    __tablename__ = "request"
    __table_args__ = (
        Index("request_client_request_uq", "owner_id", "client_request_id", unique=True,
              postgresql_where=text("client_request_id IS NOT NULL")),  # GR-08
        Index("ix_request_owner_created", "owner_id", text("created_at DESC")),
        Index("ix_request_status_open_until", "status", "open_until"),
        CheckConstraint(f"status IN {_STATUSES}", name="status"),
        CheckConstraint(f"category IN {_CATEGORIES}", name="category"),
        CheckConstraint(f"unit IN {_UNITS}", name="unit"),
        CheckConstraint("urgency IN ('LOW','MEDIUM','HIGH')", name="urgency"),
        CheckConstraint("quantity > 0 AND quantity <= 100000", name="quantity_range"),
        CheckConstraint("matched_quantity >= 0 AND matched_quantity <= quantity", name="matched_range"),  # request_matched_range
        CheckConstraint("unit NOT IN ('PIECES','BOXES') OR quantity = trunc(quantity)", name="whole_units"),
        CheckConstraint("urgency <> 'HIGH' OR needed_by IS NOT NULL", name="high_needs_date"),
        CheckConstraint("needed_by IS NULL OR open_until <= needed_by", name="open_until_order"),
        CheckConstraint("latitude BETWEEN -90 AND 90", name="latitude"),
        CheckConstraint("longitude BETWEEN -180 AND 180", name="longitude"),
    )

    owner_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID | None]
    status: Mapped[str] = mapped_column(String(20))
    item_name: Mapped[str | None] = mapped_column(String(100))
    category: Mapped[str] = mapped_column(String(30))
    quantity: Mapped[Decimal] = mapped_column(Numeric(8, 2))
    unit: Mapped[str] = mapped_column(String(10))
    matched_quantity: Mapped[Decimal] = mapped_column(Numeric(8, 2), default=Decimal(0), server_default=text("0"))
    urgency: Mapped[str] = mapped_column(String(10), default=Urgency.LOW.value)
    needed_by: Mapped[date | None]
    open_until: Mapped[date]
    notes: Mapped[str | None] = mapped_column(String(500))
    address_text: Mapped[str] = mapped_column(String(200))
    latitude: Mapped[float]
    longitude: Mapped[float]
    req_refrigerated: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    req_sealed_packaging: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    req_fits_passenger_car: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class RequestWindow(UuidPk, Base):
    """A collection window (Part I §5). A replaced window keeps its row with removed_at (GR-11)."""

    __tablename__ = "request_window"
    __table_args__ = (
        Index("ix_request_window_active", "request_id", postgresql_where=text("removed_at IS NULL")),
        CheckConstraint("end_time > start_time", name="order"),
    )

    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"))
    date: Mapped[date]
    start_time: Mapped[time]
    end_time: Mapped[time]
    removed_at: Mapped[datetime | None]


class RequestMatchEntry(UuidPk, CreatedAt, Base):
    """The ledger (FR-CNM-05): one row per confirmed match, keyed by match id (I2/I3/I4 idempotent).
    matched_quantity always equals Σ counted of CONFIRMED + COMPLETED entries (deferred trigger)."""

    __tablename__ = "request_match_entry"
    __table_args__ = (
        Index("request_match_entry_match_uq", "match_id", unique=True),
        CheckConstraint("state IN ('CONFIRMED','COMPLETED','RELEASED')", name="state"),
        CheckConstraint("counted_quantity >= 0", name="counted"),
        CheckConstraint("offer_quantity > 0", name="offer_quantity"),
        CheckConstraint(f"offer_unit IN {_UNITS}", name="offer_unit"),
    )

    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"), index=True)
    match_id: Mapped[uuid.UUID]
    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"))
    offer_quantity: Mapped[Decimal] = mapped_column(Numeric(8, 2))
    offer_unit: Mapped[str] = mapped_column(String(10))
    counted_quantity: Mapped[Decimal] = mapped_column(Numeric(8, 2))
    state: Mapped[str] = mapped_column(String(20), default=EntryState.CONFIRMED.value)
    released_at: Mapped[datetime | None]
    completed_at: Mapped[datetime | None]


class RequestStatusLog(StatusLogMixin, Base):
    """GR-10: every request status change (append-only)."""

    __tablename__ = "request_status_log"

    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"), index=True)


class RequestEdit(UuidPk, CreatedAt, Base):
    """GR-10 / FR-CNM-04: one edit record. Append-only."""

    __tablename__ = "request_edit"
    __table_args__ = (
        CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="actor_type"),
        CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name="actor"),
    )

    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request.id", ondelete="RESTRICT"), index=True)
    actor_type: Mapped[str] = mapped_column(String(20))
    actor_id: Mapped[uuid.UUID | None]


class RequestEditChange(EditChangeMixin, Base):
    """One changed field of an edit record: old and new value (GR-10). Append-only."""

    __tablename__ = "request_edit_change"

    edit_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("request_edit.id", ondelete="RESTRICT"), index=True)
