"""The request status machine (T1–T8), the only code that changes request.status.

Every function runs inside the caller's transaction on a request the caller has locked (GR-06),
checks the *effective* status (GR-09), changes it with a conditional update (GR-08: exactly one
competing action wins) and writes the status log (GR-10). Any other move → INVALID_STATUS.
"""

from __future__ import annotations

import uuid
from collections.abc import Iterable

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_status_log
from app.core.clock import amman_now, utcnow
from app.core.db import conditional_update, lock_in_order
from app.core.errors import AppError, ErrorCode
from app.modules.cnm import rules
from app.modules.cnm.models import Request, RequestEvent, RequestStatus, RequestStatusLog, RequestWindow
from app.modules.cnm.rules import RequestData, WindowData


def lock_request(session: Session, request_id: uuid.UUID) -> Request:
    r = lock_in_order(session, [(Request, request_id)])[(Request, request_id)]
    if r is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return r


def refuse(r: Request) -> AppError:
    return AppError(ErrorCode.INVALID_STATUS, current_status=rules.effective_status(r))


def _actor(actor_id: uuid.UUID | None) -> ActorType:
    return ActorType.SYSTEM if actor_id is None else ActorType.ORGANIZATION


def _move(session: Session, r: Request, allowed: Iterable[RequestStatus], to: RequestStatus, event: RequestEvent,
          actor_type: ActorType, actor_id: uuid.UUID | None, reason: str | None = None) -> str:
    """Conditional update from the request's current (effective) status; logs the change. Returns the status left."""
    current = rules.effective_status(r)
    if current not in {s.value for s in allowed}:
        raise refuse(r)
    where = [Request.id == r.id, Request.status == r.status]
    if current == RequestStatus.OPEN:
        where.append(Request.open_until >= amman_now().date())  # still effectively OPEN at write time
    if not conditional_update(session, Request, *where, status=to.value, updated_at=utcnow()):
        session.refresh(r)
        raise refuse(r)
    session.refresh(r)
    write_status_log(session, RequestStatusLog, request_id=r.id, from_status=current, to_status=to.value, event=event.value,
                     actor_type=actor_type, actor_id=None if actor_type == ActorType.SYSTEM else actor_id, reason=reason)
    return current


# ---- fields and windows ------------------------------------------------------------------------------------

FIELDS = ("item_name", "category", "quantity", "unit", "urgency", "needed_by", "open_until", "notes", "address_text",
          "latitude", "longitude", "req_refrigerated", "req_sealed_packaging", "req_fits_passenger_car")


def set_fields(r: Request, data: RequestData) -> None:
    for name in FIELDS:
        setattr(r, name, getattr(data, name))


def replace_windows(session: Session, r: Request, windows: tuple[WindowData, ...]) -> None:
    """Replace the request's windows; a window equal to an existing one keeps its row (and id).
    Replaced windows keep their rows with removed_at (GR-11)."""
    existing = list(session.execute(
        select(RequestWindow).where(RequestWindow.request_id == r.id, RequestWindow.removed_at.is_(None))
    ).scalars())
    keep: set[uuid.UUID] = set()
    for w in windows:
        same = next((x for x in existing if x.id not in keep and (x.date, x.start_time, x.end_time) == (w.date, w.start, w.end)), None)
        if same is not None:
            keep.add(same.id)
        else:
            session.add(RequestWindow(request_id=r.id, date=w.date, start_time=w.start, end_time=w.end))
    now = utcnow()
    for x in existing:
        if x.id not in keep:
            x.removed_at = now


# ---- T1, T3, T6/T7, T8: this module's endpoints and job ------------------------------------------------------


def log_created(session: Session, r: Request, owner_id: uuid.UUID) -> None:
    """T1: new → OPEN, by the charity."""
    write_status_log(session, RequestStatusLog, request_id=r.id, from_status=None, to_status=RequestStatus.OPEN.value,
                     event=RequestEvent.CREATED.value, actor_type=ActorType.ORGANIZATION, actor_id=owner_id)


def edited_to_matched(session: Session, r: Request, owner_id: uuid.UUID) -> None:
    """T3: OPEN → MATCHED when the quantity is edited down to the matched quantity (> 0)."""
    _move(session, r, (RequestStatus.OPEN,), RequestStatus.MATCHED, RequestEvent.QUANTITY_EDITED_TO_MATCHED,
          ActorType.ORGANIZATION, owner_id)


def close(session: Session, r: Request, owner_id: uuid.UUID, reason: str | None) -> str:
    """T6 (OPEN) / T7 (MATCHED) → CLOSED by the charity, optional reason. Returns the status it left."""
    return _move(session, r, (RequestStatus.OPEN, RequestStatus.MATCHED), RequestStatus.CLOSED, RequestEvent.CLOSED,
                 ActorType.ORGANIZATION, owner_id, reason)


def expire(session: Session, r: Request) -> bool:
    """T8: a stored OPEN request past its open-until date → EXPIRED (SYSTEM). False when already recorded."""
    if r.status != RequestStatus.OPEN or rules.effective_status(r) != RequestStatus.EXPIRED:
        return False
    if not conditional_update(session, Request, Request.id == r.id, Request.status == RequestStatus.OPEN.value,
                              status=RequestStatus.EXPIRED.value, updated_at=utcnow()):
        return False
    session.refresh(r)
    write_status_log(session, RequestStatusLog, request_id=r.id, from_status=RequestStatus.OPEN.value,
                     to_status=RequestStatus.EXPIRED.value, event=RequestEvent.EXPIRED.value, actor_type=ActorType.SYSTEM, actor_id=None)
    return True


# ---- T2, T4, T5: from the ledger (ledger.py) ---------------------------------------------------------------------


def fully_matched(session: Session, r: Request, actor_id: uuid.UUID | None) -> None:
    """T2: OPEN → MATCHED when a confirmed match leaves nothing remaining."""
    _move(session, r, (RequestStatus.OPEN,), RequestStatus.MATCHED, RequestEvent.FULLY_MATCHED, _actor(actor_id), actor_id)


def released_reopened(session: Session, r: Request, actor_id: uuid.UUID | None) -> None:
    """T4: MATCHED → OPEN when a release leaves something remaining."""
    _move(session, r, (RequestStatus.MATCHED,), RequestStatus.OPEN, RequestEvent.RELEASED_REOPENED, _actor(actor_id), actor_id)


def fulfilled(session: Session, r: Request, actor_id: uuid.UUID | None) -> None:
    """T5: MATCHED → FULFILLED when no confirmed match is left in progress and nothing remains."""
    _move(session, r, (RequestStatus.MATCHED,), RequestStatus.FULFILLED, RequestEvent.FULFILLED, _actor(actor_id), actor_id)
