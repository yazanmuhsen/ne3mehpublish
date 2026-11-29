"""Module 2.5 internal functions (SD §9.2, DR §2.5): P1–P9 and the TR1–TR9 triggers.

Every function runs inside the caller's transaction and returns who to notify after commit (the caller
writes the 2.8 outbox rows in the same transaction). Lock order (GR-06): account → offer → request →
match → other rows; callers already hold the earlier locks.

Effective status (GR-09, C7): an open match whose closing time (the earlier of expires_at and
viable_until) has passed is EXPIRED (expiry first or tie) or CANCELLED / COLLECTION_WINDOW_ENDED.
"""

from __future__ import annotations

import uuid
from collections.abc import Iterable
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any

from sqlalchemy import and_, exists, func, or_, select, text
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_status_log
from app.core.clock import utcnow
from app.core.db import conditional_update, lock_in_order
from app.core.errors import AppError, ErrorCode
from app.modules.aidm.models import (
    OPEN_STATUSES,
    CancelReason,
    DonationMatch,
    MatchEvent,
    MatchingRun,
    MatchStatus,
    MatchStatusLog,
    RunKind,
    RunStatus,
)


@dataclass(frozen=True)
class Recipient:
    """Someone to notify after commit: 2.8 event + params + target."""

    account_id: uuid.UUID
    event: str
    params: dict[str, Any] = field(default_factory=dict)
    target: tuple[str, uuid.UUID] | None = None


@dataclass(frozen=True)
class MatchRef:
    """The offer's confirmed (or completed) match (P9)."""

    id: uuid.UUID
    receiver_id: uuid.UUID
    status: str


# ---- effective status (C7) -----------------------------------------------------------------------------


def closes_at(m: DonationMatch) -> datetime:
    return min(m.expires_at, m.viable_until)


def closes_because(m: DonationMatch) -> str:
    return "EXPIRY" if m.expires_at <= m.viable_until else "WINDOWS"


def effective_status(m: DonationMatch, now: datetime | None = None) -> str:
    t = now or utcnow()
    if m.status in OPEN_STATUSES and t >= closes_at(m):
        return MatchStatus.EXPIRED.value if closes_because(m) == "EXPIRY" else MatchStatus.CANCELLED.value
    return m.status


def effective_cancel_reason(m: DonationMatch, now: datetime | None = None) -> str | None:
    if m.status in OPEN_STATUSES and effective_status(m, now) == MatchStatus.CANCELLED:
        return CancelReason.COLLECTION_WINDOW_ENDED.value
    return m.cancel_reason


def is_open(m: DonationMatch, now: datetime | None = None) -> bool:
    return effective_status(m, now) in OPEN_STATUSES


def open_clause(now: datetime) -> Any:
    """SQL: effectively open (stored open and not past its closing time)."""
    return and_(DonationMatch.status.in_(OPEN_STATUSES), DonationMatch.expires_at > now, DonationMatch.viable_until > now)


def open_or_confirmed_clause() -> Any:
    """SQL: rows the pair unique index counts (stored open or CONFIRMED)."""
    return DonationMatch.status.in_([*OPEN_STATUSES, MatchStatus.CONFIRMED.value])


def blocked_clause(offer_id: Any, request_id: Any) -> Any:
    """SQL: the pair was REJECTED or EXPIRED (stored, or effectively expired) — never proposed again."""
    now = utcnow()
    expired_now = and_(DonationMatch.status.in_(OPEN_STATUSES), DonationMatch.expires_at <= now,
                       DonationMatch.expires_at <= DonationMatch.viable_until)
    return exists().where(DonationMatch.offer_id == offer_id, DonationMatch.request_id == request_id,
                          or_(DonationMatch.status.in_([MatchStatus.REJECTED.value, MatchStatus.EXPIRED.value]), expired_now))


# ---- moves -----------------------------------------------------------------------------------------------


def lock_matches(session: Session, ids: Iterable[uuid.UUID]) -> list[DonationMatch]:
    rows = lock_in_order(session, [(DonationMatch, i) for i in ids])
    return [r for r in rows.values() if r is not None]


def lock_match(session: Session, match_id: uuid.UUID) -> DonationMatch:
    m = lock_in_order(session, [(DonationMatch, match_id)])[(DonationMatch, match_id)]
    if m is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return m


def move(session: Session, m: DonationMatch, to: MatchStatus, event: MatchEvent, actor_type: ActorType, actor_id: uuid.UUID | None,
         *, reason: str | None = None, cancel: CancelReason | None = None, **values: Any) -> bool:
    """Conditional update from the stored status (GR-08); logs the change (GR-10). False = another action won."""
    stored = m.status
    now = utcnow()
    closing = {"closed_at": now} if to in (MatchStatus.REJECTED, MatchStatus.EXPIRED, MatchStatus.CANCELLED, MatchStatus.COMPLETED) else {}
    if not conditional_update(session, DonationMatch, DonationMatch.id == m.id, DonationMatch.status == stored,
                              status=to.value, cancel_reason=cancel.value if cancel else None, updated_at=now,
                              version=DonationMatch.version + 1, **closing, **values):
        session.refresh(m)
        return False
    session.refresh(m)
    write_status_log(session, MatchStatusLog, match_id=m.id, from_status=stored, to_status=to.value, event=event.value,
                     actor_type=actor_type, actor_id=actor_id, reason=reason, cancel_reason=cancel.value if cancel else None)
    return True


def record_effective_close(session: Session, m: DonationMatch) -> list[Recipient]:
    """Record an open match that is past its closing time (P12); both parties are told."""
    status = effective_status(m)
    if m.status not in OPEN_STATUSES or status in OPEN_STATUSES:
        return []
    if status == MatchStatus.EXPIRED:
        ok = move(session, m, MatchStatus.EXPIRED, MatchEvent.EXPIRED, ActorType.SYSTEM, None)
        event = "MATCH_EXPIRED"
    else:
        ok = move(session, m, MatchStatus.CANCELLED, MatchEvent.CANCELLED, ActorType.SYSTEM, None,
                  cancel=CancelReason.COLLECTION_WINDOW_ENDED)
        event = "MATCH_CANCELLED_WINDOW_ENDED"
    if not ok:
        return []
    return [Recipient(a, event, {}, ("MATCH", m.id)) for a in (m.donor_id, m.receiver_id)]


# ---- P1–P3: cancel open proposals --------------------------------------------------------------------------


def _cancel_open(session: Session, where: Any, reason: CancelReason, tell: str) -> list[Recipient]:
    now = utcnow()
    ids = session.execute(select(DonationMatch.id).where(where, open_clause(now)).order_by(DonationMatch.id)).scalars().all()
    out: list[Recipient] = []
    for m in lock_matches(session, ids):
        if not is_open(m):
            continue
        if not move(session, m, MatchStatus.CANCELLED, MatchEvent.CANCELLED, ActorType.SYSTEM, None, cancel=reason):
            continue
        if tell == "donor":
            out.append(Recipient(m.donor_id, "PROPOSAL_CANCELLED", {"reason": reason.value}, ("MATCH", m.id)))
        elif tell == "receiver":
            out.append(Recipient(m.receiver_id, "PROPOSAL_CANCELLED", {"reason": reason.value}, ("MATCH", m.id)))
        else:  # P1: the counterparty of the restricted account
            other = m.receiver_id if m.donor_id == tell else m.donor_id
            out.append(Recipient(other, "COUNTERPARTY_UNAVAILABLE", {"match_id": str(m.id)}, ("MATCH", m.id)))
    return out


def cancel_open_for_account(session: Session, account_id: uuid.UUID) -> list[Recipient]:
    """P1: open matches of a suspended/deactivated account → CANCELLED ACCOUNT_RESTRICTED."""
    return _cancel_open(session, or_(DonationMatch.donor_id == account_id, DonationMatch.receiver_id == account_id),
                        CancelReason.ACCOUNT_RESTRICTED, account_id)  # type: ignore[arg-type]


def cancel_open_for_offer(session: Session, offer_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P2: OFFER_EDITED / OFFER_CANCELLED / OFFER_EXPIRED; the charities are told PROPOSAL_CANCELLED."""
    return _cancel_open(session, DonationMatch.offer_id == offer_id, CancelReason(reason), "receiver")


def cancel_open_for_request(session: Session, request_id: uuid.UUID, reason: str) -> list[Recipient]:
    """P3: REQUEST_EDITED / REQUEST_CLOSED / REQUEST_EXPIRED; the donors are told PROPOSAL_CANCELLED."""
    return _cancel_open(session, DonationMatch.request_id == request_id, CancelReason(reason), "donor")


# ---- P4 / P5: the confirmed match ------------------------------------------------------------------------


def _confirmed_of(session: Session, offer_id: uuid.UUID) -> DonationMatch | None:
    return session.execute(
        select(DonationMatch).where(DonationMatch.offer_id == offer_id, DonationMatch.status == MatchStatus.CONFIRMED.value)
    ).scalar_one_or_none()


def cancel_confirmed_match_for_offer(session: Session, offer_id: uuid.UUID, actor_id: uuid.UUID | None, reason: str | None,
                                     *, actor_type: ActorType = ActorType.ORGANIZATION) -> list[Recipient]:
    """P4: CONFIRMED → CANCELLED (CANCELLED_BY_DONOR / _BY_ADMIN), ledger release (I3), TR6 when quantity
    is left; the charity is told MATCHED_OFFER_CANCELLED (+reason). Nothing when there is no confirmed match."""
    from app.modules.cnm import ledger
    from app.modules.cnm import transitions as CT

    found = _confirmed_of(session, offer_id)
    if found is None:
        return []
    CT.lock_request(session, found.request_id)  # request before match (GR-06)
    m = lock_match(session, found.id)
    if m.status != MatchStatus.CONFIRMED:
        return []
    cancel = CancelReason.CANCELLED_BY_ADMIN if actor_type == ActorType.ADMIN else CancelReason.CANCELLED_BY_DONOR
    if not move(session, m, MatchStatus.CANCELLED, MatchEvent.CANCELLED, actor_type, actor_id, reason=reason, cancel=cancel):
        return []
    result = ledger.release_match(session, m.id, actor_id=actor_id)
    if result is not None and result.remaining > 0:
        request_matching(session, RunKind.REQUEST, m.request_id)  # TR6
    if actor_type == ActorType.ORGANIZATION:  # FR-THC-05: donor cancellation -> outcome CANCELLED (admin: 2.7 writes FAILED_COLLECTION)
        from app.modules.thc.models import Outcome
        from app.modules.thc.service import record_outcome

        record_outcome(session, m.id, Outcome.CANCELLED, reason, actor_type, actor_id)
    return [Recipient(m.receiver_id, "MATCHED_OFFER_CANCELLED", {"reason": reason}, ("MATCH", m.id))]


def complete_confirmed_match(session: Session, offer_id: uuid.UUID, actor_type: ActorType, actor_id: uuid.UUID | None) -> uuid.UUID | None:
    """P5: CONFIRMED → COMPLETED and the ledger entry completed (I4). Returns the match id, or None."""
    from app.modules.cnm import ledger
    from app.modules.cnm import transitions as CT

    found = _confirmed_of(session, offer_id)
    if found is None:
        return None
    CT.lock_request(session, found.request_id)
    m = lock_match(session, found.id)
    if m.status != MatchStatus.CONFIRMED or not move(session, m, MatchStatus.COMPLETED, MatchEvent.COMPLETED, actor_type, actor_id):
        return None
    ledger.complete_match(session, m.id, actor_id=actor_id if actor_type != ActorType.SYSTEM else None)
    return m.id


# ---- P6 / P7 / P9: reads --------------------------------------------------------------------------------------


def count_open_for_offer(session: Session, offer_id: uuid.UUID) -> int:
    return session.execute(select(func.count()).where(DonationMatch.offer_id == offer_id, open_clause(utcnow()))).scalar_one()


def count_open_for_request(session: Session, request_id: uuid.UUID) -> int:
    return session.execute(select(func.count()).where(DonationMatch.request_id == request_id, open_clause(utcnow()))).scalar_one()


def is_involved_in_offer(session: Session, account_id: uuid.UUID, offer_id: uuid.UUID) -> bool:
    """P7: the charity has or had a proposal or match on the offer."""
    return session.execute(select(exists().where(DonationMatch.offer_id == offer_id, DonationMatch.receiver_id == account_id))).scalar_one()


def is_involved_in_request(session: Session, account_id: uuid.UUID, request_id: uuid.UUID) -> bool:
    """P7: the donor has or had a proposal or match on the request."""
    return session.execute(select(exists().where(DonationMatch.request_id == request_id, DonationMatch.donor_id == account_id))).scalar_one()


def confirmed_match_for_offer(session: Session, offer_id: uuid.UUID) -> MatchRef | None:
    """P9: the offer's CONFIRMED or COMPLETED match."""
    m = session.execute(
        select(DonationMatch).where(DonationMatch.offer_id == offer_id,
                                    DonationMatch.status.in_([MatchStatus.CONFIRMED.value, MatchStatus.COMPLETED.value]))
    ).scalar_one_or_none()
    return None if m is None else MatchRef(m.id, m.receiver_id, m.status)


def read_match_for_parties(session: Session, match_id: uuid.UUID, viewer_id: uuid.UUID) -> DonationMatch | None:
    """P9 (P10 in SD): the match if the viewer is one of its two parties, else None (→ NOT_FOUND)."""
    m = session.get(DonationMatch, match_id)
    if m is None or viewer_id not in (m.donor_id, m.receiver_id):
        return None
    return m


# ---- P8: queue a matching run (TR1–TR9) -------------------------------------------------------------------------


def request_matching(session: Session, kind: RunKind, target_id: uuid.UUID | None) -> None:
    """Insert one QUEUED matching_run in the caller's transaction; coalesced with an already queued one."""
    session.execute(
        insert(MatchingRun).values(id=uuid.uuid4(), kind=kind.value, target_id=target_id, status=RunStatus.QUEUED.value,
                                   attempts=0, proposals_created=0, created_at=utcnow())
        .on_conflict_do_nothing(index_elements=["kind", "target_id"], index_where=text("status = 'QUEUED'"))
    )


def request_matching_for_offer(session: Session, offer_id: uuid.UUID) -> None:
    request_matching(session, RunKind.OFFER, offer_id)  # TR1, TR2, TR3


def request_matching_for_request(session: Session, request_id: uuid.UUID) -> None:
    request_matching(session, RunKind.REQUEST, request_id)  # TR4, TR5, TR6, TR7


def request_matching_for_account(session: Session, account_id: uuid.UUID) -> None:
    request_matching(session, RunKind.ACCOUNT, account_id)  # TR8
