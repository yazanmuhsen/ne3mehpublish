"""The request quantity ledger (FR-CNM-05, SD §7.3): I2 apply, I3 release, I4 complete.

Called by 2.5 (confirmation, cancellation) and 2.7 (completion) inside their transactions. Each
operation is keyed by the match id, idempotent, and runs under SELECT … FOR UPDATE on the request
(GR-06: the caller locks the offer first when it holds both). Counting always uses the current
values: same unit → min(offer quantity, remaining), different unit → 0. A deferred trigger checks
at commit that matched_quantity equals Σ counted of CONFIRMED + COMPLETED entries.
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.db import lock_in_order
from app.core.errors import AppError, register_error_codes
from app.modules.cnm import rules, transitions as T
from app.modules.cnm.models import EntryState, Request, RequestMatchEntry, RequestStatus

register_error_codes({"REQUEST_UNAVAILABLE": 409}, {"REQUEST_UNAVAILABLE": "The request is no longer open."})


@dataclass(frozen=True)
class LedgerResult:
    counted: Decimal
    remaining: Decimal
    request_status: str
    fully_covered: bool


def _result(r: Request, entry: RequestMatchEntry) -> LedgerResult:
    left = rules.remaining(r)
    return LedgerResult(counted=entry.counted_quantity, remaining=left, request_status=rules.effective_status(r),
                        fully_covered=left == 0)


def _confirmed_left(session: Session, request_id: uuid.UUID) -> bool:
    return session.execute(
        select(RequestMatchEntry.id).where(RequestMatchEntry.request_id == request_id,
                                           RequestMatchEntry.state == EntryState.CONFIRMED.value).limit(1)
    ).first() is not None


def apply_confirmed_match(session: Session, request_id: uuid.UUID, match_id: uuid.UUID, offer_id: uuid.UUID,
                          offer_quantity: Decimal, offer_unit: str, *, actor_id: uuid.UUID | None = None) -> LedgerResult:
    """I2. Refused with 409 REQUEST_UNAVAILABLE unless the request is effectively OPEN (Q-22); a repeat
    for the same match returns the first result. Remaining 0 → MATCHED (T2, by [actor_id] or SYSTEM)."""
    r = T.lock_request(session, request_id)
    existing = session.execute(select(RequestMatchEntry).where(RequestMatchEntry.match_id == match_id)).scalar_one_or_none()
    if existing is not None:
        if existing.request_id != r.id:
            raise ValueError("match already recorded on another request")
        return _result(r, existing)
    if rules.effective_status(r) != RequestStatus.OPEN or rules.remaining(r) <= 0:
        raise AppError("REQUEST_UNAVAILABLE", current_status=rules.effective_status(r))
    counted = min(Decimal(offer_quantity), rules.remaining(r)) if offer_unit == r.unit else Decimal(0)
    entry = RequestMatchEntry(request_id=r.id, match_id=match_id, offer_id=offer_id, offer_quantity=Decimal(offer_quantity),
                              offer_unit=offer_unit, counted_quantity=counted, state=EntryState.CONFIRMED.value)
    session.add(entry)
    r.matched_quantity = r.matched_quantity + counted
    r.updated_at = utcnow()
    session.flush()
    if rules.remaining(r) == 0:
        T.fully_matched(session, r, actor_id)
    return _result(r, entry)


def _lock_entry(session: Session, match_id: uuid.UUID) -> tuple[Request, RequestMatchEntry] | None:
    found = session.execute(select(RequestMatchEntry.id, RequestMatchEntry.request_id)
                            .where(RequestMatchEntry.match_id == match_id)).first()
    if found is None:
        return None
    entry_id, request_id = found
    r = T.lock_request(session, request_id)  # request before its ledger rows (GR-06)
    entry = lock_in_order(session, [(RequestMatchEntry, entry_id)])[(RequestMatchEntry, entry_id)]
    return r, entry


def release_match(session: Session, match_id: uuid.UUID, *, actor_id: uuid.UUID | None = None) -> LedgerResult | None:
    """I3: CONFIRMED → RELEASED once, M −= counted. MATCHED with remaining > 0 → OPEN (T4); MATCHED with
    nothing remaining and no CONFIRMED left → FULFILLED (T5). CLOSED/EXPIRED: no status change (AC-CNM-49).
    None when the match never reached the ledger."""
    locked = _lock_entry(session, match_id)
    if locked is None:
        return None
    r, entry = locked
    if entry.state != EntryState.CONFIRMED:
        return _result(r, entry)  # already released or completed: nothing to do (idempotent)
    entry.state = EntryState.RELEASED.value
    entry.released_at = utcnow()
    r.matched_quantity = r.matched_quantity - entry.counted_quantity
    r.updated_at = utcnow()
    session.flush()
    if r.status == RequestStatus.MATCHED:
        if rules.remaining(r) > 0:
            T.released_reopened(session, r, actor_id)
        elif not _confirmed_left(session, r.id):
            T.fulfilled(session, r, actor_id)
    return _result(r, entry)


def complete_match(session: Session, match_id: uuid.UUID, *, actor_id: uuid.UUID | None = None) -> LedgerResult | None:
    """I4: CONFIRMED → COMPLETED once (M unchanged). MATCHED with no CONFIRMED left → FULFILLED (T5).
    CLOSED/EXPIRED/OPEN: no status change. None when the match never reached the ledger."""
    locked = _lock_entry(session, match_id)
    if locked is None:
        return None
    r, entry = locked
    if entry.state != EntryState.CONFIRMED:
        return _result(r, entry)
    entry.state = EntryState.COMPLETED.value
    entry.completed_at = utcnow()
    session.flush()
    if r.status == RequestStatus.MATCHED and rules.remaining(r) == 0 and not _confirmed_left(session, r.id):
        T.fulfilled(session, r, actor_id)
    return _result(r, entry)
