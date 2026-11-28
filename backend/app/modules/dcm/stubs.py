"""Stubs for the matching module (2.5), with the real signatures (SD §9.2). Each is replaced there.

Until 2.5 exists there are no proposals or matches, so P2/P4 cancel nothing and P6/P7/P9 report none.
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
    """Someone to notify after commit, returned by P2/P4 (event + params for 2.8's notify)."""

    account_id: uuid.UUID
    event: str
    params: dict[str, Any]
    target: tuple[str, uuid.UUID] | None = None


@dataclass(frozen=True)
class MatchRef:
    """The offer's confirmed (or completed) match (P9/P10)."""

    id: uuid.UUID
    receiver_id: uuid.UUID
    status: str


# STUB: replaced by module 2.5
def cancel_open_proposals_for_offer(session: Session, offer_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P2: open matches of the offer → CANCELLED (OFFER_EDITED / OFFER_CANCELLED / OFFER_EXPIRED), inside
    the caller's transaction; returns the counterparties to tell PROPOSAL_CANCELLED after commit."""
    log.info("STUB P2 cancel_open_proposals_for_offer(offer=%s, reason=%s): no matching module yet", offer_id, reason)
    return []


# STUB: replaced by module 2.5
def cancel_confirmed_match_for_offer(session: Session, offer_id: uuid.UUID, actor_id: uuid.UUID | None,
                                     reason: str | None) -> list[Recipient]:
    """P4: the CONFIRMED match → CANCELLED (CANCELLED_BY_DONOR / _BY_ADMIN), ledger release (I3), matching
    re-queued; returns the charity to tell MATCHED_OFFER_CANCELLED (+reason) after commit."""
    log.info("STUB P4 cancel_confirmed_match_for_offer(offer=%s): no matching module yet", offer_id)
    return []


# STUB: replaced by module 2.5
def count_open_proposals(session: Session, offer_id: uuid.UUID) -> int:
    """P6: open proposals of the offer (the detail's open-proposal count)."""
    return 0


# STUB: replaced by module 2.5
def is_involved(session: Session, account_id: uuid.UUID, offer_id: uuid.UUID) -> bool:
    """P7: the account has or had a proposal or match on the offer (PFR-DCM-02)."""
    return False


# STUB: replaced by module 2.5
def confirmed_match_for_offer(session: Session, offer_id: uuid.UUID) -> MatchRef | None:
    """P9/P10: the offer's CONFIRMED or COMPLETED match, if any."""
    return None


# STUB: replaced by module 2.5
def request_matching_for_offer(session: Session, offer_id: uuid.UUID) -> None:
    """P8 = TR1 (create) / TR3 (edit): queue a matching run for the offer, inside the caller's transaction."""
    log.info("STUB P8 request_matching_for_offer(offer=%s): no matching module yet", offer_id)
