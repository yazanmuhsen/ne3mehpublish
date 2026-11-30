"""Module 2.13 tables (SD §6): review, review_moderation_log. Reports of reviews use the 2.6 `report` table (D-26)."""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import Boolean, CheckConstraint, ForeignKey, Index, SmallInteger, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, CreatedAt, UuidPk, utcnow


class Direction(StrEnum):
    RECEIVER_REVIEWS_DONOR = "RECEIVER_REVIEWS_DONOR"
    DONOR_REVIEWS_RECEIVER = "DONOR_REVIEWS_RECEIVER"


class Visibility(StrEnum):
    VISIBLE = "VISIBLE"
    REMOVED = "REMOVED"


RECEIVER_FIELDS = ("overall_rating", "quality_rating", "condition_rating", "freshness_rating")
DONOR_FIELDS = ("overall_rating", "communication_rating", "coordination_rating", "punctuality_rating")
ALL_RATINGS = ("overall_rating", "quality_rating", "condition_rating", "freshness_rating", "communication_rating", "coordination_rating",
               "punctuality_rating")


def _range(col: str) -> CheckConstraint:
    return CheckConstraint(f"{col} IS NULL OR {col} BETWEEN 1 AND 5", name=f"{col}_range")


class Review(UuidPk, CreatedAt, Base):
    """FR-ORR-01…04: one per party per donation, never edited or deleted; only `visibility` moves (FR-ORR-09)."""

    __tablename__ = "review"
    __table_args__ = (
        Index("review_party_uq", "match_id", "reviewer_id", unique=True),
        Index("review_client_request_uq", "reviewer_id", "client_request_id", unique=True),
        Index("ix_review_reviewee_created", "reviewee_id", "created_at"),
        CheckConstraint("direction IN ('RECEIVER_REVIEWS_DONOR','DONOR_REVIEWS_RECEIVER')", name="direction"),
        CheckConstraint("visibility IN ('VISIBLE','REMOVED')", name="visibility"),
        *(_range(c) for c in ALL_RATINGS),
        CheckConstraint(
            "direction <> 'RECEIVER_REVIEWS_DONOR' OR (quality_rating IS NOT NULL AND condition_rating IS NOT NULL "
            "AND quantity_matched IS NOT NULL AND communication_rating IS NULL AND coordination_rating IS NULL AND punctuality_rating IS NULL)",
            name="receiver_shape"),
        CheckConstraint(
            "direction <> 'DONOR_REVIEWS_RECEIVER' OR (communication_rating IS NOT NULL AND coordination_rating IS NOT NULL "
            "AND punctuality_rating IS NOT NULL AND quality_rating IS NULL AND condition_rating IS NULL AND freshness_rating IS NULL "
            "AND quantity_matched IS NULL)",
            name="donor_shape"),
        CheckConstraint("comment IS NULL OR char_length(comment) BETWEEN 1 AND 500", name="comment_length"),
        CheckConstraint("reviewer_id <> reviewee_id", name="not_self"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("donation_match.id", ondelete="RESTRICT"))
    reviewer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    reviewee_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    client_request_id: Mapped[uuid.UUID]
    direction: Mapped[str] = mapped_column(String(30))
    overall_rating: Mapped[int] = mapped_column(SmallInteger)
    quality_rating: Mapped[int | None] = mapped_column(SmallInteger)
    condition_rating: Mapped[int | None] = mapped_column(SmallInteger)
    freshness_rating: Mapped[int | None] = mapped_column(SmallInteger)
    quantity_matched: Mapped[bool | None] = mapped_column(Boolean)
    communication_rating: Mapped[int | None] = mapped_column(SmallInteger)
    coordination_rating: Mapped[int | None] = mapped_column(SmallInteger)
    punctuality_rating: Mapped[int | None] = mapped_column(SmallInteger)
    comment: Mapped[str | None] = mapped_column(String(500))
    visibility: Mapped[str] = mapped_column(String(10), default=Visibility.VISIBLE.value)
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class ReviewModerationLog(UuidPk, CreatedAt, Base):
    """FR-ORR-09 / GR-10: every Keep / Remove with its reason and administrator; append-only."""

    __tablename__ = "review_moderation_log"
    __table_args__ = (
        CheckConstraint("action IN ('KEEP','REMOVE')", name="action"),
        CheckConstraint("char_length(reason) BETWEEN 1 AND 500", name="reason_length"),
    )

    review_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("review.id", ondelete="RESTRICT"), index=True)
    action: Mapped[str] = mapped_column(String(10))
    from_visibility: Mapped[str] = mapped_column(String(10))
    to_visibility: Mapped[str] = mapped_column(String(10))
    reason: Mapped[str] = mapped_column(String(500))
    admin_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
