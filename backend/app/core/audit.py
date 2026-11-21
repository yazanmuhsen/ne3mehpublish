"""GR-10 audit: status logs, edit-change records and the AdminActionLog (D-27). Append-only.

Each module defines its own log tables with these mixins (e.g. OfferStatusLog) and writes them
in the same transaction as the change. The database blocks UPDATE/DELETE/TRUNCATE on every
log table with the forbid_update_delete() trigger (core/migration_ops.py).
"""

from __future__ import annotations

import uuid
from enum import StrEnum
from typing import Any, TypeVar

from sqlalchemy import CheckConstraint, ForeignKey, Index, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, Session, declared_attr, mapped_column

from app.core.db import Base, CreatedAt, UuidPk


class ActorType(StrEnum):
    ADMIN = "ADMIN"
    ORGANIZATION = "ORGANIZATION"
    SYSTEM = "SYSTEM"


REASON_MAX = 500  # GR-14 default length for reasons


class StatusLogMixin(UuidPk, CreatedAt):
    """from/to status, event, reason, actor_type, actor_id (null only for SYSTEM), time."""

    from_status: Mapped[str | None] = mapped_column(String(40))
    to_status: Mapped[str] = mapped_column(String(40))
    event: Mapped[str] = mapped_column(String(60))
    reason: Mapped[str | None] = mapped_column(String(REASON_MAX))
    actor_type: Mapped[str] = mapped_column(String(20))
    actor_id: Mapped[uuid.UUID | None]

    @declared_attr.directive
    def __table_args__(cls) -> tuple[Any, ...]:
        return (
            CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="actor_type"),
            CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name="actor"),
        )


class EditChangeMixin(UuidPk):
    """One changed field of an edit record: old and new value (GR-10)."""

    field_name: Mapped[str] = mapped_column(String(60))
    old_value: Mapped[Any] = mapped_column(JSONB, nullable=True)
    new_value: Mapped[Any] = mapped_column(JSONB, nullable=True)


L = TypeVar("L", bound=StatusLogMixin)


def write_status_log(
    session: Session,
    log_model: type[L],
    *,
    from_status: str | None,
    to_status: str,
    event: str,
    actor_type: ActorType,
    actor_id: uuid.UUID | None,
    reason: str | None = None,
    **subject: Any,
) -> L:
    """Insert one status-log row inside the caller's transaction.

    `subject` carries the log table's own foreign key, e.g. account_id=...
    """
    if (actor_type == ActorType.SYSTEM) != (actor_id is None):
        raise ValueError("actor_id must be null exactly when actor_type is SYSTEM")
    row = log_model(
        from_status=from_status,
        to_status=to_status,
        event=event,
        reason=reason,
        actor_type=actor_type.value,
        actor_id=actor_id,
        **subject,
    )
    session.add(row)
    return row


class AdminActionLog(UuidPk, CreatedAt, Base):
    """FR-AM-04 / D-27: one row in the transaction of every administrator write."""

    __tablename__ = "admin_action_log"
    __table_args__ = (Index("ix_admin_action_log_created_at", "created_at"),)

    admin_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    action: Mapped[str] = mapped_column(String(60))
    target_type: Mapped[str] = mapped_column(String(40))
    target_id: Mapped[uuid.UUID | None]
    reason: Mapped[str | None] = mapped_column(String(REASON_MAX))
    details: Mapped[dict[str, Any] | None] = mapped_column(JSONB)


def write_admin_action(
    session: Session,
    *,
    admin_id: uuid.UUID,
    action: str,
    target_type: str,
    target_id: uuid.UUID | None,
    reason: str | None = None,
    details: dict[str, Any] | None = None,
) -> AdminActionLog:
    row = AdminActionLog(
        admin_id=admin_id,
        action=action,
        target_type=target_type,
        target_id=target_id,
        reason=reason,
        details=details,
    )
    session.add(row)
    return row
