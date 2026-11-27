"""Push and email senders (SD §12.3), run by the worker on every poll (NFR-PERF-05: well within 1 min).

Each row: claim (FOR UPDATE SKIP LOCKED + lease, ED-07) → read recipient status, language and tokens
(short transaction) → send outside any transaction → record the outcome (second transaction).
Back-off 1, 2, 4, 8, 16 min; FAILED after 6 attempts. A failure never touches the business rows (GR-07).
"""

from __future__ import annotations

import logging
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import delete, or_, select

from app.core.auth.models import Account, AccountStatus
from app.core.clock import utcnow
from app.core.config import get_config
from app.core.db import unit_of_work
from app.modules.na.models import DeliveryStatus, DeviceToken, EmailOutbox, Notification
from app.modules.na.providers import PushMessage, TokenResult, get_email_provider, get_push_provider
from app.modules.na.templates import email_text, push_text

log = logging.getLogger("ne3meh.na.senders")

_RESTRICTED = (AccountStatus.SUSPENDED.value, AccountStatus.DEACTIVATED.value)
NO_DEVICE = "NO_DEVICE"
ACCOUNT_RESTRICTED = "ACCOUNT_RESTRICTED"


def backoff(attempts: int) -> timedelta:
    """After attempt n (1-based): 1, 2, 4, 8, 16 minutes (SD §12.3)."""
    return timedelta(minutes=min(2 ** (attempts - 1), 16))


def _lease() -> timedelta:
    return timedelta(seconds=get_config().job_lease_seconds)


# ============================================================================ push


def claim_push_batch(limit: int | None = None) -> list[uuid.UUID]:
    now = utcnow()
    with unit_of_work() as uow:
        ids = uow.session.execute(
            select(Notification.id)
            .where(Notification.push_status == DeliveryStatus.PENDING.value, Notification.push_next_at <= now,
                   or_(Notification.push_lease_until.is_(None), Notification.push_lease_until < now))
            .order_by(Notification.push_next_at, Notification.id)
            .limit(limit or get_config().notification_batch_size)
            .with_for_update(skip_locked=True)
        ).scalars().all()
        for n in uow.session.execute(select(Notification).where(Notification.id.in_(ids))).scalars():
            n.push_lease_until = now + _lease()
        return list(ids)


def send_push(notification_id: uuid.UUID) -> str:
    """Deliver one claimed notification to every device of its recipient. Returns the new push status."""
    # 1. Read what to send (status at send time, FR-NA-02; language at send time, FR-BIA-04).
    with unit_of_work() as uow:
        n = uow.session.get(Notification, notification_id, with_for_update=True)
        if n is None or n.push_status != DeliveryStatus.PENDING.value:
            return n.push_status if n is not None else DeliveryStatus.SKIPPED.value
        account = uow.session.get(Account, n.recipient_id)
        if account is None or account.status in _RESTRICTED:
            _finish_push(n, DeliveryStatus.SKIPPED, ACCOUNT_RESTRICTED)
            return n.push_status
        tokens = uow.session.execute(select(DeviceToken.token).where(DeviceToken.account_id == n.recipient_id)).scalars().all()
        if not tokens:
            _finish_push(n, DeliveryStatus.SKIPPED, NO_DEVICE)  # the in-app row is still there
            return n.push_status
        title, body = push_text(n.event_code, n.params or {}, account.preferred_language)
        data = {"notification_id": str(n.id), "event_code": n.event_code, "target_type": n.target_type or "",
                "target_id": str(n.target_id) if n.target_id else ""}
        message = PushMessage(title=title, body=body, data=data)
        token_list = list(tokens)

    # 2. Send (no transaction open: a slow provider holds no locks; the lease keeps others away).
    try:
        results = get_push_provider().send(message, token_list)
    except Exception as exc:  # noqa: BLE001 — a provider crash is a temporary failure
        log.exception("push provider failed for notification %s", notification_id)
        results = {t: (TokenResult.RETRY, f"{type(exc).__name__}: {exc}") for t in token_list}

    # 3. Record: invalid tokens deleted; any success → SENT; otherwise retry or give up.
    invalid = [t for t, (r, _) in results.items() if r == TokenResult.INVALID]
    errors = [e for _, (r, e) in results.items() if r == TokenResult.RETRY and e]
    with unit_of_work() as uow:
        if invalid:
            uow.session.execute(delete(DeviceToken).where(DeviceToken.token.in_(invalid)))
        n = uow.session.get(Notification, notification_id, with_for_update=True)
        assert n is not None
        if n.push_status != DeliveryStatus.PENDING.value:
            return n.push_status
        n.push_attempts += 1
        if any(r == TokenResult.OK for r, _ in results.values()):
            _finish_push(n, DeliveryStatus.SENT, None)
            n.push_sent_at = utcnow()
        elif errors:
            _retry_push(n, "; ".join(errors)[:1000])
        else:
            _finish_push(n, DeliveryStatus.SKIPPED, NO_DEVICE)  # every token was invalid and is now removed
        return n.push_status


def _finish_push(n: Notification, status: DeliveryStatus, error: str | None) -> None:
    n.push_status = status.value
    n.push_last_error = error
    n.push_lease_until = None


def _retry_push(n: Notification, error: str) -> None:
    n.push_last_error = error
    n.push_lease_until = None
    if n.push_attempts >= get_config().notification_max_attempts:
        n.push_status = DeliveryStatus.FAILED.value
    else:
        n.push_next_at = utcnow() + backoff(n.push_attempts)


def run_push_once() -> int:
    ids = claim_push_batch()
    for notification_id in ids:
        try:
            send_push(notification_id)
        except Exception:  # noqa: BLE001 — one bad row never stops the others; its lease expires and it retries
            log.exception("push sender crashed on %s", notification_id)
    return len(ids)


# ============================================================================ email


def claim_email_batch(limit: int | None = None) -> list[uuid.UUID]:
    now = utcnow()
    with unit_of_work() as uow:
        ids = uow.session.execute(
            select(EmailOutbox.id)
            .where(EmailOutbox.status == DeliveryStatus.PENDING.value, EmailOutbox.next_attempt_at <= now,
                   or_(EmailOutbox.lease_until.is_(None), EmailOutbox.lease_until < now))
            .order_by(EmailOutbox.next_attempt_at, EmailOutbox.id)
            .limit(limit or get_config().notification_batch_size)
            .with_for_update(skip_locked=True)
        ).scalars().all()
        for e in uow.session.execute(select(EmailOutbox).where(EmailOutbox.id.in_(ids))).scalars():
            e.lease_until = now + _lease()
        return list(ids)


def _scrubbed(params: dict[str, Any]) -> dict[str, Any]:
    """A sent (or abandoned) PASSWORD_RESET keeps no usable link in the database (NFR-SEC-07)."""
    return {k: v for k, v in params.items() if k != "link"}


def send_email(email_id: uuid.UUID) -> str:
    """Deliver one claimed account email (sent whatever the account's status: FR-NA-02 exception)."""
    with unit_of_work() as uow:
        e = uow.session.get(EmailOutbox, email_id, with_for_update=True)
        if e is None or e.status != DeliveryStatus.PENDING.value:
            return e.status if e is not None else DeliveryStatus.SKIPPED.value
        account = uow.session.get(Account, e.account_id)
        assert account is not None
        to = account.email
        text = email_text(e.event_code, e.params or {}, account.preferred_language, account.name)

    error: str | None = None
    try:
        get_email_provider().send(to, text)
    except Exception as exc:  # noqa: BLE001 — SMTP down, refused, timeout: retry later
        log.warning("email %s to account %s failed: %s", email_id, e.account_id, exc)
        error = f"{type(exc).__name__}: {exc}"[:1000]

    with unit_of_work() as uow:
        e = uow.session.get(EmailOutbox, email_id, with_for_update=True)
        assert e is not None
        if e.status != DeliveryStatus.PENDING.value:
            return e.status
        e.attempts += 1
        e.lease_until = None
        now = utcnow()
        if error is None:
            e.status, e.sent_at, e.finished_at, e.last_error = DeliveryStatus.SENT.value, now, now, None
            e.params = _scrubbed(e.params or {})
        else:
            e.last_error = error
            if e.attempts >= get_config().notification_max_attempts:
                e.status, e.finished_at = DeliveryStatus.FAILED.value, now
                e.params = _scrubbed(e.params or {})
            else:
                e.next_attempt_at = now + backoff(e.attempts)
        return e.status


def run_email_once() -> int:
    ids = claim_email_batch()
    for email_id in ids:
        try:
            send_email(email_id)
        except Exception:  # noqa: BLE001
            log.exception("email sender crashed on %s", email_id)
    return len(ids)
