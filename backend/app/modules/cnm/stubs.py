"""Stubs for the matching module (2.5), with the real signatures (SD §9.2). Each is replaced there.

Until 2.5 exists there are no proposals, so P3 cancels nothing and P6/P7 report none.
"""

from __future__ import annotations

import logging
import uuid

from sqlalchemy.orm import Session

from app.modules.dcm.stubs import Recipient

log = logging.getLogger("ne3meh.stubs")

__all__ = ["Recipient", "cancel_open_proposals_for_request", "count_open_proposals_for_request",
           "is_involved_in_request", "request_matching_for_request"]


# STUB: replaced by module 2.5
def cancel_open_proposals_for_request(session: Session, request_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P3: open matches of the request → CANCELLED (REQUEST_EDITED / REQUEST_CLOSED / REQUEST_EXPIRED),
    inside the caller's transaction; returns the counterparties to tell PROPOSAL_CANCELLED after commit."""
    log.info("STUB P3 cancel_open_proposals_for_request(request=%s, reason=%s): no matching module yet", request_id, reason)
    return []


# STUB: replaced by module 2.5
def count_open_proposals_for_request(session: Session, request_id: uuid.UUID) -> int:
    """P6: open proposals of the request (the detail's open-proposal count)."""
    return 0


# STUB: replaced by module 2.5
def is_involved_in_request(session: Session, account_id: uuid.UUID, request_id: uuid.UUID) -> bool:
    """P7: the account has or had a proposal or match on the request (PFR-CNM-02)."""
    return False


# STUB: replaced by module 2.5
def request_matching_for_request(session: Session, request_id: uuid.UUID) -> None:
    """P8 = TR4 (create) / TR5 (edit): queue a matching run for the request, inside the caller's transaction."""
    log.info("STUB P8 request_matching_for_request(request=%s): no matching module yet", request_id)
