"""Part I §6 settings: two typed single-row tables (System Design ED-10, Q-09), version-checked.

Values are seeded by migration 0001 with the Part I §6 defaults and are never hard-coded in
application code. Allowed ranges are CHECK constraints in the database. This module only READS;
editing (with version check and logging) is added by 2.5 (matching settings) and 2.11.
"""

from __future__ import annotations

import dataclasses
import uuid
from datetime import datetime
from decimal import Decimal
from typing import Any

from sqlalchemy import ForeignKey, Numeric, SmallInteger, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, Session, mapped_column

from app.core.db import Base, CreatedAt, UuidPk

SINGLE_ROW_ID = 1


class PlatformSettings(Base):
    __tablename__ = "platform_settings"

    id: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    version: Mapped[int]
    updated_at: Mapped[datetime]

    # Accounts (2.1) — failures and idle timeout are *fixed*
    login_lockout_failures: Mapped[int]
    login_lockout_minutes: Mapped[int]
    session_idle_minutes: Mapped[int]
    password_reset_validity_minutes: Mapped[int]
    # Coordination and handoff (2.7)
    collection_reminder_first_hours: Mapped[int]
    collection_reminder_second_hours: Mapped[int]
    second_confirmation_reminder_hours: Mapped[int]
    under_review_limit_hours: Mapped[int]
    no_confirmation_limit_hours: Mapped[int]
    no_arrangement_limit_hours: Mapped[int]  # 2.11: hours (was days)
    # Administration (2.11)
    under_review_highlight_days: Mapped[int]
    # Impact (2.10) — kg per meal kept here per DR §6 (Q-09)
    kg_per_meal: Mapped[Decimal] = mapped_column(Numeric(10, 3))
    # Recognition (2.14)
    top_contributors_n: Mapped[int]
    ranking_weight_completed: Mapped[int]
    ranking_weight_kg: Mapped[int]
    ranking_weight_consistency: Mapped[int]
    ranking_weight_rating: Mapped[int]
    max_active_placements: Mapped[int]
    # Tags (2.15)
    tag_highly_rated_min_average: Mapped[Decimal] = mapped_column(Numeric(3, 2))
    tag_highly_rated_min_reviews: Mapped[int]
    tag_premium_min_average: Mapped[Decimal] = mapped_column(Numeric(3, 2))
    tag_premium_min_reviews: Mapped[int]
    tag_premium_min_completed: Mapped[int]
    tag_reassessment_schedule: Mapped[str] = mapped_column(String(10))
    # Volunteering (2.16) — *fixed* (D-04)
    min_independent_participants: Mapped[int]


class MatchingSettings(Base):
    __tablename__ = "matching_settings"

    id: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    version: Mapped[int]
    updated_at: Mapped[datetime]

    weight_s: Mapped[int]
    weight_q: Mapped[int]
    weight_l: Mapped[int]
    weight_a: Mapped[int]
    weight_u: Mapped[int]
    near_distance_km: Mapped[int]
    max_distance_km: Mapped[int]
    min_handoff_overlap_minutes: Mapped[int]
    min_match_score: Mapped[int]
    proposal_response_hours: Mapped[int]


class _SettingLogMixin(UuidPk, CreatedAt):
    settings_version: Mapped[int]
    field_name: Mapped[str] = mapped_column(String(60))
    old_value: Mapped[Any] = mapped_column(JSONB, nullable=True)
    new_value: Mapped[Any] = mapped_column(JSONB, nullable=True)
    actor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))  # the administrator


class PlatformSettingLog(_SettingLogMixin, Base):
    __tablename__ = "platform_setting_log"


class MatchingSettingLog(_SettingLogMixin, Base):
    __tablename__ = "matching_setting_log"


# ---- read-only accessors ----------------------------------------------------------------------


def _snapshot_type(model: type[Base]) -> type:
    columns = [c.key for c in model.__table__.columns if c.key != "id"]  # type: ignore[attr-defined]
    return dataclasses.make_dataclass(f"{model.__name__}Snapshot", columns, frozen=True)


PlatformSettingsSnapshot = _snapshot_type(PlatformSettings)
MatchingSettingsSnapshot = _snapshot_type(MatchingSettings)


def _read(session: Session, model: type[Base], snapshot_type: type) -> Any:
    row = session.get(model, SINGLE_ROW_ID, populate_existing=True)
    if row is None:
        raise RuntimeError(f"{model.__tablename__} is not seeded — run `alembic upgrade head`")
    return snapshot_type(**{f.name: getattr(row, f.name) for f in dataclasses.fields(snapshot_type)})


def get_platform_settings(session: Session) -> Any:
    """Current platform settings as a frozen snapshot (attribute access, e.g. .session_idle_minutes)."""
    return _read(session, PlatformSettings, PlatformSettingsSnapshot)


def get_matching_settings(session: Session) -> Any:
    """Current matching settings snapshot. A matching run reads this once at its start (PFR-AIDM-04)."""
    return _read(session, MatchingSettings, MatchingSettingsSnapshot)
