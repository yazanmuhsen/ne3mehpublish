"""Stubs for functions other modules will provide. Each has the real signature and only logs.

The 2.8 stubs (notify, send_account_email) were replaced by app.modules.na in module 2.8; P1 and
TR8 now call module 2.5.
"""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass
from typing import Any

from sqlalchemy.orm import Session

log = logging.getLogger("ne3meh.stubs")


@dataclass(frozen=True)
class Recipient:
    """Someone to notify after commit (returned by P1 and friends)."""

    account_id: uuid.UUID
    event: str
    payload: dict[str, Any]


# replaced by module 2.5
def cancel_pending_proposals(session: Session, account_id: uuid.UUID) -> list[Recipient]:
    """P1 (SD §9.2): open matches of the account → CANCELLED ACCOUNT_RESTRICTED, inside the
    caller's transaction; returns the counterparties to tell COUNTERPARTY_UNAVAILABLE."""
    from app.modules.aidm import internal as aidm

    return [Recipient(r.account_id, r.event, dict(r.params)) for r in aidm.cancel_open_for_account(session, account_id)]


# replaced by module 2.5
def request_matching_for_account(session: Session, account_id: uuid.UUID) -> None:
    """P8 / TR8 (SD §9.2): queue a matching run for the account, inside the caller's transaction."""
    from app.modules.aidm import internal as aidm

    aidm.request_matching_for_account(session, account_id)


# replaced by module 2.15
def tags_for(account: Any) -> list[dict[str, Any]]:
    """Tags shown on the public profile (BR-OVAM-06, FR-OQST-04)."""
    from sqlalchemy.orm import object_session

    from app.modules.oqst.service import tags_for as oqst_tags

    return oqst_tags(object_session(account), account)


# replaced by module 2.13
def rating_summary(session: Any, account_id: uuid.UUID) -> dict[str, Any] | None:
    """{"average", "count"} of visible reviews, or None = "No ratings yet" (FR-ORR-05)."""
    from app.modules.orr.service import rating_summary as orr_rating

    return orr_rating(session, account_id)
