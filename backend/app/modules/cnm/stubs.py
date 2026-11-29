"""Calls into the matching module (2.5), with the signatures SD §9.2 gives. The stubs that stood here
until module 2.5 were replaced by these delegates (P3, P6, P7, P8 = TR4/TR5)."""

from __future__ import annotations

import uuid

from sqlalchemy.orm import Session

from app.modules.aidm import internal as _aidm
from app.modules.aidm.internal import Recipient

__all__ = ["Recipient", "cancel_open_proposals_for_request", "count_open_proposals_for_request",
           "is_involved_in_request", "request_matching_for_request"]


# replaced by module 2.5
def cancel_open_proposals_for_request(session: Session, request_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P3: open matches of the request → CANCELLED (REQUEST_EDITED / REQUEST_CLOSED / REQUEST_EXPIRED),
    inside the caller's transaction; returns the counterparties to tell PROPOSAL_CANCELLED after commit."""
    return _aidm.cancel_open_for_request(session, request_id, reason)


# replaced by module 2.5
def count_open_proposals_for_request(session: Session, request_id: uuid.UUID) -> int:
    """P6: open proposals of the request (the detail's open-proposal count)."""
    return _aidm.count_open_for_request(session, request_id)


# replaced by module 2.5
def is_involved_in_request(session: Session, account_id: uuid.UUID, request_id: uuid.UUID) -> bool:
    """P7: the account has or had a proposal or match on the request (PFR-CNM-02)."""
    return _aidm.is_involved_in_request(session, account_id, request_id)


# replaced by module 2.5
def request_matching_for_request(session: Session, request_id: uuid.UUID) -> None:
    """P8 = TR4 (create) / TR5 (edit): a QUEUED run, processed after commit."""
    _aidm.request_matching_for_request(session, request_id)
