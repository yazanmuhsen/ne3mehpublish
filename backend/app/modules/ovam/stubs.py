"""Stubs for functions other modules will provide. Each has the real signature and only logs.

Notifications and emails are registered to run after commit (GR-07): the real 2.8 inserts
outbox rows in the caller's transaction, which the worker delivers after commit.
"""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass
from typing import Any

from sqlalchemy.orm import Session

from app.core.db import UnitOfWork

log = logging.getLogger("ne3meh.stubs")


@dataclass(frozen=True)
class Recipient:
    """Someone to notify after commit (returned by P1 and friends)."""

    account_id: uuid.UUID
    event: str
    payload: dict[str, Any]


# STUB: replaced by module 2.5
def cancel_pending_proposals(session: Session, account_id: uuid.UUID) -> list[Recipient]:
    """P1 (SD §9.2): open matches of the account → CANCELLED ACCOUNT_RESTRICTED, inside the
    caller's transaction; returns the counterparties to tell COUNTERPARTY_UNAVAILABLE."""
    log.info("STUB P1 cancel_pending_proposals(account=%s): no matching module yet", account_id)
    return []


# STUB: replaced by module 2.5
def request_matching_for_account(session: Session, account_id: uuid.UUID) -> None:
    """P8 / TR8 (SD §9.2): queue a matching run for the account, inside the caller's transaction."""
    log.info("STUB P8 request_matching_for_account(account=%s): no matching module yet", account_id)


# STUB: replaced by module 2.8
def notify(uow: UnitOfWork, recipient_id: uuid.UUID, event: str, payload: dict[str, Any] | None = None) -> None:
    """In-app + push notification (FR-NA-01): written in the transaction, delivered after commit."""
    data = dict(payload or {})
    uow.after_commit(lambda: log.info("STUB notify %s → account %s %s", event, recipient_id, data))


# STUB: replaced by module 2.8
def send_account_email(uow: UnitOfWork, account_id: uuid.UUID, event: str, payload: dict[str, Any] | None = None) -> None:
    """Account email (GR-15: account events and password reset only), in the recipient's language.
    For PASSWORD_RESET the payload carries the link; the log shows it so reset can be tried in dev."""
    data = dict(payload or {})
    uow.after_commit(lambda: log.info("STUB email %s → account %s %s", event, account_id, data))


# STUB: replaced by module 2.15
def tags_for(account: Any) -> list[dict[str, Any]]:
    """Tags shown on the public profile (BR-OVAM-06). Verified and the others belong to 2.15."""
    return []


# STUB: replaced by module 2.13
def rating_summary(account_id: uuid.UUID) -> dict[str, Any] | None:
    """{"average", "count"} of visible reviews, or None = "No ratings yet" (FR-ORR-05)."""
    return None
