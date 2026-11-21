"""Minimal Account (Part I §2, PFR-OVAM-01) + status log + auth sessions. Module 2.1 extends these."""

from __future__ import annotations

import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import CheckConstraint, ForeignKey, Index, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.audit import StatusLogMixin
from app.core.clock import utcnow
from app.core.db import Base, CreatedAt, UuidPk, Versioned


class Role(StrEnum):
    ORG = "ORG"
    ADMIN = "ADMIN"


class AccountStatus(StrEnum):
    PENDING_APPROVAL = "PENDING_APPROVAL"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    SUSPENDED = "SUSPENDED"
    DEACTIVATED = "DEACTIVATED"


class Category(StrEnum):
    BUSINESS = "BUSINESS"
    CHARITY = "CHARITY"
    SCHOOL_UNIVERSITY = "SCHOOL_UNIVERSITY"
    INDEPENDENT_VOLUNTEER = "INDEPENDENT_VOLUNTEER"


class OrgType(StrEnum):
    DONATOR = "DONATOR"
    RECEIVER = "RECEIVER"
    VOLUNTEER_PROVIDER = "VOLUNTEER_PROVIDER"


class Kind(StrEnum):
    INSTITUTIONAL = "INSTITUTIONAL"
    INDEPENDENT = "INDEPENDENT"


class Language(StrEnum):
    AR = "ar"
    EN = "en"


# Part I §2 / D-02: type and kind derive from the category.
CATEGORY_TYPE: dict[Category, tuple[OrgType, Kind | None]] = {
    Category.BUSINESS: (OrgType.DONATOR, None),
    Category.CHARITY: (OrgType.RECEIVER, None),
    Category.SCHOOL_UNIVERSITY: (OrgType.VOLUNTEER_PROVIDER, Kind.INSTITUTIONAL),
    Category.INDEPENDENT_VOLUNTEER: (OrgType.VOLUNTEER_PROVIDER, Kind.INDEPENDENT),
}


class SessionEndReason(StrEnum):
    LOGOUT = "LOGOUT"
    IDLE = "IDLE"
    ACCOUNT_SUSPENDED = "ACCOUNT_SUSPENDED"
    ACCOUNT_DEACTIVATED = "ACCOUNT_DEACTIVATED"


class Account(UuidPk, CreatedAt, Versioned, Base):
    __tablename__ = "account"
    __table_args__ = (
        CheckConstraint("email = lower(email)", name="email_lowercase"),
        CheckConstraint("role IN ('ORG','ADMIN')", name="role"),
        CheckConstraint(
            "status IN ('PENDING_APPROVAL','APPROVED','REJECTED','SUSPENDED','DEACTIVATED')", name="status"
        ),
        CheckConstraint("language IN ('ar','en')", name="language"),
        # SD §6.3 account_admin_shape: administrators have no category/type/kind and are always APPROVED.
        CheckConstraint(
            "role <> 'ADMIN' OR (category IS NULL AND org_type IS NULL AND kind IS NULL AND status = 'APPROVED')",
            name="admin_shape",
        ),
        # SD §6.3 account_category_type: type and kind derive from the category (D-02).
        CheckConstraint(
            "role <> 'ORG' OR ("
            "(category = 'BUSINESS' AND org_type = 'DONATOR' AND kind IS NULL) OR "
            "(category = 'CHARITY' AND org_type = 'RECEIVER' AND kind IS NULL) OR "
            "(category = 'SCHOOL_UNIVERSITY' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INSTITUTIONAL') OR "
            "(category = 'INDEPENDENT_VOLUNTEER' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INDEPENDENT'))",
            name="category_type",
        ),
        CheckConstraint("char_length(name) BETWEEN 2 AND 100", name="name_length"),
    )

    # PFR-OVAM-01.3: one account per email, case-insensitive, reserved forever (accounts are never deleted).
    email: Mapped[str] = mapped_column(String(254), unique=True)
    password_hash: Mapped[str] = mapped_column(String(200))
    role: Mapped[str] = mapped_column(String(10))
    status: Mapped[str] = mapped_column(String(20))
    category: Mapped[str | None] = mapped_column(String(30))
    org_type: Mapped[str | None] = mapped_column(String(30))
    kind: Mapped[str | None] = mapped_column(String(20))
    name: Mapped[str] = mapped_column(String(100))
    language: Mapped[str] = mapped_column(String(2), default=Language.AR.value)
    updated_at: Mapped[datetime] = mapped_column(default=lambda: utcnow(), onupdate=lambda: utcnow())
    last_login_at: Mapped[datetime | None]


class AccountStatusLog(StatusLogMixin, Base):
    """GR-10 log of every account status change (append-only)."""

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
