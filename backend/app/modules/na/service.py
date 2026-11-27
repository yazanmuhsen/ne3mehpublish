"""Module 2.8 service (docs/contracts/na.md).

`notify` and `send_account_email` run inside the caller's transaction (ED-04): they only insert
outbox rows; the workers deliver after commit (GR-07). Everything else serves endpoints N1–N4.
"""

from __future__ import annotations

import hashlib
import uuid
from collections.abc import Iterable
from typing import Any

from fastapi.encoders import jsonable_encoder
from sqlalchemy import delete, func, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus
from app.core.auth.service import register_logout_hook
from app.core.clock import utcnow
from app.core.db import unit_of_work
from app.core.errors import AppError, ErrorCode
from app.core.permissions import Principal
from app.core.schemas import PAGE_SIZE
from app.modules.na.events import EventCode, is_email, is_in_app
from app.modules.na.models import DeviceToken, EmailOutbox, Notification, Platform

_RESTRICTED = (AccountStatus.SUSPENDED.value, AccountStatus.DEACTIVATED.value)


def _dedupe_key(event: EventCode, target_id: uuid.UUID | str | None, extra: str | None) -> str:
    """SD §12.2: {EVENT}:{target_id}[:{extra}]."""
    key = f"{event.value}:{target_id if target_id is not None else '-'}"
    return f"{key}:{extra}" if extra else key


def _params(params: dict[str, Any] | None) -> dict[str, Any]:
    return jsonable_encoder(params or {})  # UUIDs, dates and Decimals as JSON strings


# ============================================================================ internal API (other modules)


def notify(
    session: Session,
    recipients: Iterable[uuid.UUID],
    event: EventCode | str,
    params: dict[str, Any] | None = None,
    target: tuple[str, uuid.UUID] | None = None,
    dedupe_extra: str | None = None,
) -> int:
    """Write one in-app + push notification per recipient, inside the caller's transaction.

    - In-app + push events only (an email-only event is a programming error → ValueError).
    - Suspended / Deactivated recipients get nothing (FR-NA-02); the status is read now (GR-03).
    - The same (recipient, dedupe_key) twice writes one row (ED-12, GR-08).
    Returns the number of rows written.
    """
    ev = EventCode(event)
    if not is_in_app(ev):
        raise ValueError(f"{ev} is an email-only event; use send_account_email")
    ids = list(dict.fromkeys(recipients))
    if not ids:
        return 0
    eligible = session.execute(
        select(Account.id).where(Account.id.in_(ids), Account.status.not_in(_RESTRICTED)).order_by(Account.id)
    ).scalars().all()
    if not eligible:
        return 0
    target_type, target_id = target if target is not None else (None, None)
    key = _dedupe_key(ev, target_id, dedupe_extra)
    data = _params(params)
    now = utcnow()
    rows = [
        {"id": uuid.uuid4(), "recipient_id": rid, "event_code": ev.value, "params": data, "target_type": target_type,
         "target_id": target_id, "dedupe_key": key, "push_status": "PENDING", "push_attempts": 0, "push_next_at": now,
         "created_at": now}
        for rid in eligible
    ]
    written = session.execute(
        insert(Notification).values(rows).on_conflict_do_nothing(constraint="uq_notification_recipient_dedupe")
        .returning(Notification.id)
    ).scalars().all()
    return len(written)


def send_account_email(
    session: Session,
    account_id: uuid.UUID,
    event: EventCode | str,
    params: dict[str, Any] | None = None,
    dedupe_extra: str | None = None,
) -> bool:
    """Queue an account email (GR-15: account events and PASSWORD_RESET only), inside the caller's
    transaction. Sent whatever the account's status (account emails are the FR-NA-02 exception).
    Returns False when the same dedupe_key was already queued."""
    ev = EventCode(event)
    if not is_email(ev):
        raise ValueError(f"{ev} has no email channel (GR-15)")
    now = utcnow()
    result = session.execute(
        insert(EmailOutbox)
        .values(id=uuid.uuid4(), account_id=account_id, event_code=ev.value, params=_params(params),
                dedupe_key=_dedupe_key(ev, account_id, dedupe_extra), status="PENDING", attempts=0,
                next_attempt_at=now, created_at=now)
        .on_conflict_do_nothing(index_elements=["dedupe_key"])
        .returning(EmailOutbox.id)
    ).first()
    return result is not None


def remove_account_devices(session: Session, account_id: uuid.UUID) -> int:
    """Suspension / deactivation: nothing may be pushed to the account any more (FR-NA-02, Q-15)."""
    return session.execute(delete(DeviceToken).where(DeviceToken.account_id == account_id)).rowcount or 0


def remove_session_devices(session: Session, session_id: uuid.UUID) -> None:
    """Logout removes the token that session registered (Q-15). Runs inside the logout transaction."""
    session.execute(delete(DeviceToken).where(DeviceToken.session_id == session_id))


register_logout_hook(remove_session_devices)


# ============================================================================ endpoints


def token_hash(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def register_device(session: Session, principal: Principal, token: str, platform: Platform) -> None:
    """N1: idempotent upsert by token; a token held by another account moves to the caller (Q-15)."""
    now = utcnow()
    session.rollback()
    with unit_of_work(session) as uow:
        stmt = insert(DeviceToken).values(
            id=uuid.uuid4(), account_id=principal.id, token=token, token_hash=token_hash(token), platform=platform.value,
            session_id=principal.session_id, last_registered_at=now, created_at=now,
        )
        uow.session.execute(
            stmt.on_conflict_do_update(
                index_elements=["token_hash"],
                set_={"account_id": principal.id, "platform": platform.value, "session_id": principal.session_id,
                      "last_registered_at": now},
            )
        )


def notification_out(n: Notification) -> dict[str, Any]:
    return {
        "id": n.id, "event_code": n.event_code, "params": n.params, "target_type": n.target_type,
        "target_id": n.target_id, "read": n.read_at is not None, "created_at": n.created_at,
    }


def list_notifications(session: Session, principal: Principal, unread_only: bool, page: int) -> dict[str, Any]:
    """N2: newest first (created_at, then id), 20 per page (GR-13), plus the total unread count."""
    mine = Notification.recipient_id == principal.id
    shown = select(Notification).where(mine)
    if unread_only:
        shown = shown.where(Notification.read_at.is_(None))
    total = session.execute(select(func.count()).select_from(shown.subquery())).scalar_one()
    unread = session.execute(
        select(func.count()).select_from(Notification).where(mine, Notification.read_at.is_(None))
    ).scalar_one()
    rows = session.execute(
        shown.order_by(Notification.created_at.desc(), Notification.id.desc()).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)
    ).scalars().all()
    return {"items": [notification_out(n) for n in rows], "page": page, "page_size": PAGE_SIZE, "total": total,
            "unread_count": unread}


def mark_read(session: Session, principal: Principal, notification_id: uuid.UUID) -> None:
    """N3: the caller's own row only (another's or unknown → 404); already read → no change (GR-08)."""
    session.rollback()
    with unit_of_work(session) as uow:
        changed = uow.session.execute(
            update(Notification)
            .where(Notification.id == notification_id, Notification.recipient_id == principal.id, Notification.read_at.is_(None))
            .values(read_at=utcnow())
        ).rowcount
        if not changed:
            exists = uow.session.execute(
                select(Notification.id).where(Notification.id == notification_id, Notification.recipient_id == principal.id)
            ).first()
            if exists is None:
                raise AppError(ErrorCode.NOT_FOUND)


def mark_all_read(session: Session, principal: Principal) -> int:
    """N4: every unread row of the caller. Rows created afterwards stay unread."""
    session.rollback()
    with unit_of_work(session) as uow:
        return uow.session.execute(
            update(Notification)
            .where(Notification.recipient_id == principal.id, Notification.read_at.is_(None))
            .values(read_at=utcnow())
        ).rowcount or 0
