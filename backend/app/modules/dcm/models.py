"""Module 2.2 tables (SD §6): offer, offer_window, offer_photo, offer_status_log, offer_edit,
offer_edit_change. A Draft (2.3) is an offer row with status DRAFT."""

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


class OfferStatus(StrEnum):
    DRAFT = "DRAFT"
    AVAILABLE = "AVAILABLE"
    MATCHED = "MATCHED"
    COLLECTED = "COLLECTED"
    UNDER_REVIEW = "UNDER_REVIEW"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"
    EXPIRED = "EXPIRED"


FINAL_STATUSES = frozenset({OfferStatus.COMPLETED, OfferStatus.CANCELLED, OfferStatus.EXPIRED})


class Category(StrEnum):
    COOKED_FOOD = "COOKED_FOOD"
    PACKAGED_FOOD = "PACKAGED_FOOD"
    FRESH_PRODUCE = "FRESH_PRODUCE"
    CLOTHING = "CLOTHING"
    CLEANING_SUPPLIES = "CLEANING_SUPPLIES"
    FURNITURE = "FURNITURE"
    SCHOOL_SUPPLIES = "SCHOOL_SUPPLIES"
    HYGIENE_PRODUCTS = "HYGIENE_PRODUCTS"
    OTHER = "OTHER"


FOOD_CATEGORIES = frozenset({Category.COOKED_FOOD, Category.PACKAGED_FOOD, Category.FRESH_PRODUCE})  # Part I §5


class Unit(StrEnum):
    KG = "KG"
    PIECES = "PIECES"
    BOXES = "BOXES"
    LITRES = "LITRES"


WHOLE_UNITS = frozenset({Unit.PIECES, Unit.BOXES})


class Origin(StrEnum):
    MANUAL = "MANUAL"
    AI = "AI"


class OfferEvent(StrEnum):
    CREATED = "CREATED"  # T1
    CONFIRMED_FROM_DRAFT = "CONFIRMED_FROM_DRAFT"  # T3
    MATCHED = "MATCHED"  # T5
    CANCELLED = "CANCELLED"  # T6 / T9 / T14
    EXPIRED = "EXPIRED"  # T7
    COLLECTED = "COLLECTED"  # T8
    UNDER_REVIEW = "UNDER_REVIEW"  # T10 / T12
    COMPLETED = "COMPLETED"  # T11 / T13


class EditKind(StrEnum):
    EDIT = "EDIT"
    PHOTO_ADDED = "PHOTO_ADDED"
    PHOTO_REMOVED = "PHOTO_REMOVED"


_STATUSES = "('DRAFT','AVAILABLE','MATCHED','COLLECTED','UNDER_REVIEW','COMPLETED','CANCELLED','EXPIRED')"
_FOOD = "('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE')"
_CATEGORIES = "('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE','CLOTHING','CLEANING_SUPPLIES','FURNITURE','SCHOOL_SUPPLIES','HYGIENE_PRODUCTS','OTHER')"
_LIVE = (
    "status = 'DRAFT' OR (item_name IS NOT NULL AND category IS NOT NULL AND quantity IS NOT NULL AND unit IS NOT NULL "
    "AND availability_start IS NOT NULL AND availability_end IS NOT NULL AND pickup_address_text IS NOT NULL "
    "AND pickup_latitude IS NOT NULL AND pickup_longitude IS NOT NULL)"
)


class Offer(UuidPk, CreatedAt, Versioned, Base):
    """One item offered by an Approved Donator (FR-DCM-02). Fields may be empty only while DRAFT."""

    __tablename__ = "offer"
    __table_args__ = (
        Index("offer_client_request_uq", "owner_id", "client_request_id", unique=True,
              postgresql_where=text("client_request_id IS NOT NULL")),  # GR-08
        Index("ix_offer_owner_created", "owner_id", text("created_at DESC")),
        Index("ix_offer_status_end", "status", "availability_end"),
        CheckConstraint(f"status IN {_STATUSES}", name="status"),
        CheckConstraint("origin IN ('MANUAL','AI')", name="origin"),
        CheckConstraint("status <> 'DRAFT' OR origin = 'AI'", name="draft_origin"),  # offer_draft_origin
        CheckConstraint(_LIVE, name="complete_when_live"),  # offer_complete_when_live
        CheckConstraint(f"category IS NULL OR category IN {_CATEGORIES}", name="category"),
        CheckConstraint("unit IS NULL OR unit IN ('KG','PIECES','BOXES','LITRES')", name="unit"),
        CheckConstraint("quantity IS NULL OR (quantity > 0 AND quantity <= 100000)", name="quantity_range"),
        CheckConstraint("unit NOT IN ('PIECES','BOXES') OR quantity IS NULL OR quantity = trunc(quantity)", name="whole_units"),
        CheckConstraint(f"status = 'DRAFT' OR category NOT IN {_FOOD} OR expiry_date IS NOT NULL", name="expiry_food"),
        CheckConstraint("availability_end IS NULL OR availability_start IS NULL OR availability_end >= availability_start",  # Q-20: same day allowed
                        name="availability_order"),
        CheckConstraint("pickup_latitude IS NULL OR pickup_latitude BETWEEN -90 AND 90", name="latitude"),
        CheckConstraint("pickup_longitude IS NULL OR pickup_longitude BETWEEN -180 AND 180", name="longitude"),
    )

    owner_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID | None]
    status: Mapped[str] = mapped_column(String(20))
    origin: Mapped[str] = mapped_column(String(10), default=Origin.MANUAL.value)
    # 2.3: the extraction this Draft/offer came from; RESTRICT keeps the description while an offer refers to it (FR-AIDIE-05).
    ai_source_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("ai_extraction.id", ondelete="RESTRICT"))
    item_name: Mapped[str | None] = mapped_column(String(100))
    category: Mapped[str | None] = mapped_column(String(30))
    quantity: Mapped[Decimal | None] = mapped_column(Numeric(8, 2))
    unit: Mapped[str | None] = mapped_column(String(10))
    expiry_date: Mapped[date | None]
    availability_start: Mapped[date | None]
    availability_end: Mapped[date | None]
    notes: Mapped[str | None] = mapped_column(String(500))
    pickup_address_text: Mapped[str | None] = mapped_column(String(200))
    pickup_latitude: Mapped[float | None]
    pickup_longitude: Mapped[float | None]
    handling_refrigerated: Mapped[bool | None]
    handling_sealed_packaging: Mapped[bool | None]
    handling_fits_passenger_car: Mapped[bool | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class OfferWindow(UuidPk, Base):
    """A collection window (Part I §5): one date, start and end time (Asia/Amman), end after start.
    A window replaced by an edit keeps its row with removed_at (GR-11: business records are kept)."""

    __tablename__ = "offer_window"
    __table_args__ = (
        Index("ix_offer_window_active", "offer_id", postgresql_where=text("removed_at IS NULL")),
        CheckConstraint("end_time > start_time", name="order"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"))
    date: Mapped[date]
    start_time: Mapped[time]
    end_time: Mapped[time]
    removed_at: Mapped[datetime | None]


class OfferPhoto(UuidPk, CreatedAt, Base):
    """FR-DCM-07: 0–5 active photos. A removed photo keeps its row (removed_at) as history (GR-11)."""

    __tablename__ = "offer_photo"
    __table_args__ = (Index("ix_offer_photo_active", "offer_id", postgresql_where=text("removed_at IS NULL")),)

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"))
    file_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("stored_file.id", ondelete="RESTRICT"))
    removed_at: Mapped[datetime | None]


class OfferStatusLog(StatusLogMixin, Base):
    """GR-10: every offer status change (append-only)."""

    __tablename__ = "offer_status_log"

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"), index=True)


class OfferEdit(UuidPk, CreatedAt, Base):
    """GR-10 / FR-DCM-04.4: one edit record (field changes or a photo added/removed). Append-only."""

    __tablename__ = "offer_edit"
    __table_args__ = (
        CheckConstraint("kind IN ('EDIT','PHOTO_ADDED','PHOTO_REMOVED')", name="kind"),
        CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="actor_type"),
        CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name="actor"),
    )

    offer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer.id", ondelete="RESTRICT"), index=True)
    kind: Mapped[str] = mapped_column(String(20))
    actor_type: Mapped[str] = mapped_column(String(20))
    actor_id: Mapped[uuid.UUID | None]


class OfferEditChange(EditChangeMixin, Base):
    """One changed field of an edit record: old and new value (GR-10). Append-only."""

    __tablename__ = "offer_edit_change"

    edit_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("offer_edit.id", ondelete="RESTRICT"), index=True)
