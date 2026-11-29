"""Calls into the matching module (2.5), with the signatures SD §9.2 gives. The stubs that stood here
until module 2.5 were replaced by these delegates (P2, P4, P6, P7, P9, P8 = TR1/TR2/TR3)."""

from __future__ import annotations

import uuid

from sqlalchemy.orm import Session

from app.modules.aidm import internal as _aidm
from app.modules.aidm.internal import MatchRef, Recipient

__all__ = ["MatchRef", "Recipient", "cancel_confirmed_match_for_offer", "cancel_open_proposals_for_offer", "confirmed_match_for_offer",
           "count_open_proposals", "is_involved", "request_matching_for_offer"]


# replaced by module 2.5
def cancel_open_proposals_for_offer(session: Session, offer_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P2: open matches of the offer → CANCELLED (OFFER_EDITED / OFFER_CANCELLED / OFFER_EXPIRED), inside
    the caller's transaction; returns the counterparties to tell PROPOSAL_CANCELLED after commit."""
    return _aidm.cancel_open_for_offer(session, offer_id, reason)


# replaced by module 2.5
def cancel_confirmed_match_for_offer(session: Session, offer_id: uuid.UUID, actor_id: uuid.UUID | None,
                                     reason: str | None) -> list[Recipient]:
    """P4: the CONFIRMED match → CANCELLED_BY_DONOR, ledger release (I3), TR6; returns the charity to
    tell MATCHED_OFFER_CANCELLED (+reason) after commit."""
    return _aidm.cancel_confirmed_match_for_offer(session, offer_id, actor_id, reason)


# replaced by module 2.5
def count_open_proposals(session: Session, offer_id: uuid.UUID) -> int:
    """P6: open proposals of the offer (the detail's open-proposal count)."""
    return _aidm.count_open_for_offer(session, offer_id)


# replaced by module 2.5
def is_involved(session: Session, account_id: uuid.UUID, offer_id: uuid.UUID) -> bool:
    """P7: the account has or had a proposal or match on the offer (PFR-DCM-02)."""
    return _aidm.is_involved_in_offer(session, account_id, offer_id)


# replaced by module 2.5
def confirmed_match_for_offer(session: Session, offer_id: uuid.UUID) -> MatchRef | None:
    """P9/P10: the offer's CONFIRMED or COMPLETED match, if any."""
    return _aidm.confirmed_match_for_offer(session, offer_id)


# replaced by module 2.5
def request_matching_for_offer(session: Session, offer_id: uuid.UUID) -> None:
    """P8 = TR1 (create) / TR2 (Draft confirmed) / TR3 (edit): a QUEUED run, processed after commit."""
    _aidm.request_matching_for_offer(session, offer_id)
