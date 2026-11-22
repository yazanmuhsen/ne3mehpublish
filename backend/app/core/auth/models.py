"""Account (Part I §2, module 2.1 Part B §2) + status log + auth sessions.

The foundation created these tables; module 2.1 (OVAM) owns and extends them (migration 0003).
"""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, Float, ForeignKey, Index, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import StatusLogMixin
from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk, Versioned


class Role(StrEnum):
    ORG = "ORG"
    ADMIN = "ADMIN"


class AccountStatus(StrEnum):
    PENDING = "PENDING"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    SUSPENDED = "SUSPENDED"
    DEACTIVATED = "DEACTIVATED"


class Category(StrEnum):
    BUSINESS = "BUSINESS"
    CHARITY = "CHARITY"
    SCHOOL = "SCHOOL"
    UNIVERSITY = "UNIVERSITY"
    INDEPENDENT_VOLUNTEER = "INDEPENDENT_VOLUNTEER"


class OrgType(StrEnum):
    DONATOR = "DONATOR"
    RECEIVER = "RECEIVER"
    VOLUNTEER_PROVIDER = "VOLUNTEER_PROVIDER"


class Kind(StrEnum):
    INSTITUTIONAL = "INSTITUTIONAL"
    INDEPENDENT = "INDEPENDENT"


class Language(StrEnum):
    AR = "AR"
    EN = "EN"


# BR-OVAM-01: type and kind derive from the category.
CATEGORY_TYPE: dict[Category, tuple[OrgType, Kind | None]] = {
    Category.BUSINESS: (OrgType.DONATOR, None),
    Category.CHARITY: (OrgType.RECEIVER, None),
    Category.SCHOOL: (OrgType.VOLUNTEER_PROVIDER, Kind.INSTITUTIONAL),
    Category.UNIVERSITY: (OrgType.VOLUNTEER_PROVIDER, Kind.INSTITUTIONAL),
    Category.INDEPENDENT_VOLUNTEER: (OrgType.VOLUNTEER_PROVIDER, Kind.INDEPENDENT),
}


def needs_registration(category: Category | str | None) -> bool:
    """Registration number + supporting document (BR-OVAM-01)."""
    return category is not None and category != Category.INDEPENDENT_VOLUNTEER


def needs_location(category: Category | str | None) -> bool:
    """Map location required for Business and Charity (BR-OVAM-01)."""
    return category in (Category.BUSINESS, Category.CHARITY)


class SessionEndReason(StrEnum):
    LOGOUT = "LOGOUT"
    IDLE = "IDLE"
    ACCOUNT_SUSPENDED = "ACCOUNT_SUSPENDED"
    ACCOUNT_DEACTIVATED = "ACCOUNT_DEACTIVATED"


class StatusEvent(StrEnum):
    """AccountStatusLog.event (module 2.1 Part B §2)."""

    REGISTERED = "REGISTERED"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    RESUBMITTED = "RESUBMITTED"
    SUSPENDED = "SUSPENDED"
    DEACTIVATED = "DEACTIVATED"
    REACTIVATED = "REACTIVATED"


_ORG_COMPLETE = (
    # A REJECTED account may be incomplete while it is being corrected (S6a: PATCH, then document,
    # then resubmit); resubmission checks completeness for the new category (BR-OVAM-01).
    "role <> 'ORG' OR status = 'REJECTED' OR ("
    "address_text IS NOT NULL AND contact_person_name IS NOT NULL AND phone IS NOT NULL "
    "AND (category = 'INDEPENDENT_VOLUNTEER' OR (registration_number IS NOT NULL AND document_file_id IS NOT NULL)) "
    "AND (category NOT IN ('BUSINESS','CHARITY') OR latitude IS NOT NULL) "
    "AND (category <> 'INDEPENDENT_VOLUNTEER' OR participant_count IS NOT NULL))"
)


class Account(UuidPk, CreatedAt, Versioned, Base):
    __tablename__ = "account"
    __table_args__ = (
        CheckConstraint("email = lower(email)", name="email_lowercase"),
        CheckConstraint("role IN ('ORG','ADMIN')", name="role"),
        CheckConstraint("status IN ('PENDING','APPROVED','REJECTED','SUSPENDED','DEACTIVATED')", name="status"),
        CheckConstraint("preferred_language IN ('AR','EN')", name="language"),
        # BR-OVAM-13: administrator rows hold identity fields only and are always APPROVED.
        CheckConstraint(
            "role <> 'ADMIN' OR (category IS NULL AND org_type IS NULL AND kind IS NULL AND status = 'APPROVED' "
            "AND registration_number IS NULL AND address_text IS NULL AND latitude IS NULL AND contact_person_name IS NULL "
            "AND phone IS NULL AND logo_file_id IS NULL AND document_file_id IS NULL AND participant_count IS NULL)",
            name="admin_shape",
        ),
        # BR-OVAM-01: type and kind derive from the category.
        CheckConstraint(
            "role <> 'ORG' OR ("
            "(category = 'BUSINESS' AND org_type = 'DONATOR' AND kind IS NULL) OR "
            "(category = 'CHARITY' AND org_type = 'RECEIVER' AND kind IS NULL) OR "
            "(category IN ('SCHOOL','UNIVERSITY') AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INSTITUTIONAL') OR "
            "(category = 'INDEPENDENT_VOLUNTEER' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INDEPENDENT'))",
            name="category_type",
        ),
        CheckConstraint(_ORG_COMPLETE, name="org_complete"),
        CheckConstraint("char_length(name) BETWEEN 2 AND 100", name="name_length"),
        CheckConstraint("(latitude IS NULL) = (longitude IS NULL)", name="location_pair"),
        CheckConstraint("latitude IS NULL OR (latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180)", name="location_range"),
        CheckConstraint(
            "participant_count IS NULL OR (participant_count >= 1 AND category = 'INDEPENDENT_VOLUNTEER')",
            name="participants",
        ),
        CheckConstraint("failed_login_count >= 0", name="failed_login_count"),
        Index("ix_account_status", "status"),
    )

    # PFR-OVAM-01.3 / FR-OVAM-06.5: one account per email, case-insensitive, reserved forever.
    email: Mapped[str] = mapped_column(String(254), unique=True)
    password_hash: Mapped[str] = mapped_column(String(200))
    role: Mapped[str] = mapped_column(String(10))
    status: Mapped[str] = mapped_column(String(20))
    category: Mapped[str | None] = mapped_column(String(30))
    org_type: Mapped[str | None] = mapped_column(String(30))
    kind: Mapped[str | None] = mapped_column(String(20))
    name: Mapped[str] = mapped_column(String(100))
    registration_number: Mapped[str | None] = mapped_column(String(50))
    description: Mapped[str | None] = mapped_column(String(500))
    address_text: Mapped[str | None] = mapped_column(String(200))
    latitude: Mapped[float | None] = mapped_column(Float)
    longitude: Mapped[float | None] = mapped_column(Float)
    contact_person_name: Mapped[str | None] = mapped_column(String(100))
    phone: Mapped[str | None] = mapped_column(String(16))
    logo_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("stored_file.id", ondelete="RESTRICT", use_alter=True))
    document_file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("stored_file.id", ondelete="RESTRICT", use_alter=True))
    participant_count: Mapped[int | None]
    preferred_language: Mapped[str] = mapped_column(String(2), default=Language.AR.value)
    failed_login_count: Mapped[int] = mapped_column(default=0)
    locked_until: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow(), onupdate=lambda: utcnow())
    last_login_at: Mapped[datetime | None]

    @property
    def is_admin(self) -> bool:
        return self.role == Role.ADMIN.value


class AccountStatusLog(StatusLogMixin, Base):
    """GR-10 / BR-OVAM-11: every account status change (append-only)."""

    __tablename__ = "account_status_log"

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"), index=True)


class AuthSession(UuidPk, CreatedAt, Base):
    """Opaque bearer token stored as SHA-256 (NFR-SEC-07, SD ED-05). 30-min sliding idle expiry."""

    __tablename__ = "auth_session"
    __table_args__ = (
        Index("ix_auth_session_account_open", "account_id", postgresql_where="ended_at IS NULL"),
        CheckConstraint(
            "end_reason IS NULL OR end_reason IN ('LOGOUT','IDLE','ACCOUNT_SUSPENDED','ACCOUNT_DEACTIVATED')",
            name="end_reason",
        ),
        CheckConstraint("(ended_at IS NULL) = (end_reason IS NULL)", name="ended"),
    )

    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    last_seen_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())
    ended_at: Mapped[datetime | None]
    end_reason: Mapped[str | None] = mapped_column(String(30))
