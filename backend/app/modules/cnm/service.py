"""Module 2.4 service (docs/contracts/cnm.md). Endpoints 1–6; the status machine is transitions.py
and the quantity ledger is ledger.py.

State-changing calls lock in GR-06 order (account → request), re-read the owner's status (GR-03),
check the effective status (GR-09), write logs/edit records (GR-10) and outbox rows (GR-07) in the
same transaction; matching runs (TR4/TR5) and notifications are delivered after commit.
"""

from __future__ import annotations

import uuid
from datetime import date
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import ActorType
from app.core.auth.models import Role
from app.core.clock import amman_now, utcnow
from app.core.db import unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules import na
from app.modules.cnm import ledger, rules, stubs, transitions as T, views  # noqa: F401 — ledger registers its error code
from app.modules.cnm.models import EntryState, Request, RequestEdit, RequestEditChange, RequestMatchEntry, RequestStatus
from app.modules.cnm.rules import RequestData
from app.modules.dcm.models import Offer

register_error_codes({"REQUEST_CHANGED": 409}, {"REQUEST_CHANGED": "The request was changed by someone else."})


def _today() -> date:
    return amman_now().date()


def _send(session: Session, recipients: list[stubs.Recipient]) -> None:
    """P3's counterparties are told after commit (2.8 outbox rows written now)."""
    for r in recipients:
        na.notify(session, [r.account_id], r.event, r.params, r.target)


# ============================================================================== 1. create


def create(session: Session, principal: Principal, client_request_id: uuid.UUID, data: RequestData) -> tuple[dict[str, Any], bool]:
    """FR-CNM-01..03/06, T1. Returns (request, created). A repeated client_request_id returns the stored
    request (GR-08), even if the new body differs."""
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            lock_account_for_update(uow.session, principal.id)  # GR-03: still Approved
            existing = uow.session.execute(
                select(Request).where(Request.owner_id == principal.id, Request.client_request_id == client_request_id)
            ).scalar_one_or_none()
            if existing is not None:
                return views.request_out(uow.session, existing, owner_view=True), False
            clean = rules.validate_request(data)
            r = Request(owner_id=principal.id, client_request_id=client_request_id, status=RequestStatus.OPEN.value, version=1)
            T.set_fields(r, clean)
            uow.session.add(r)
            uow.session.flush()
            T.replace_windows(uow.session, r, clean.windows)
            T.log_created(uow.session, r, principal.id)
            stubs.request_matching_for_request(uow.session, r.id)  # TR4 (P8), processed after commit
            uow.session.flush()
            return views.request_out(uow.session, r, owner_view=True), True
    except IntegrityError as exc:  # the same client_request_id at the same moment: the other request won
        if "request_client_request_uq" not in str(exc.orig):
            raise
        session.rollback()
        r = session.execute(
            select(Request).where(Request.owner_id == principal.id, Request.client_request_id == client_request_id)
        ).scalar_one_or_none()
        if r is None:
            raise
        return views.request_out(session, r, owner_view=True), False


# ============================================================================== 2, 3, 6. read


def list_mine(session: Session, principal: Principal, status: RequestStatus | None, page: int) -> dict[str, Any]:
    """PFR-CNM-01: own requests, effective-status filter, newest first, 20 per page."""
    today = _today()
    base = select(Request).where(Request.owner_id == principal.id)
    if status is not None:
        base = base.where(rules.effective_status_matches(status, today))
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(Request.created_at.desc(), Request.id.desc()).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [views.request_list_item(r, today) for r in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def _readable(session: Session, principal: Principal, request_id: uuid.UUID) -> Request:
    """Owner or an administrator; anything else → NOT_FOUND (GR-02)."""
    r = session.get(Request, request_id)
    if r is None:
        raise AppError(ErrorCode.NOT_FOUND)
    if principal.role == Role.ADMIN.value or r.owner_id == principal.id:
        return r
    raise AppError(ErrorCode.NOT_FOUND)


def detail(session: Session, principal: Principal, request_id: uuid.UUID) -> dict[str, Any]:
    r = _readable(session, principal, request_id)
    return views.request_out(session, r, owner_view=r.owner_id == principal.id)


def history(session: Session, principal: Principal, request_id: uuid.UUID) -> dict[str, Any]:
    return views.history_out(session, _readable(session, principal, request_id))


# ============================================================================== 4. edit


_PLAIN = ("item_name", "category", "unit", "urgency", "needed_by", "open_until", "notes", "address_text", "latitude", "longitude")


def _value(v: Any) -> Any:
    if v is None:
        return None
    if hasattr(v, "isoformat"):
        return v.isoformat()
    return v


def _handling_text(d: RequestData) -> str:
    def yn(v: bool) -> str:
        return "yes" if v else "no"

    return (f"refrigerated={yn(d.req_refrigerated)}, sealed_packaging={yn(d.req_sealed_packaging)}, "
            f"fits_passenger_car={yn(d.req_fits_passenger_car)}")


def _changes(before: RequestData, after: RequestData) -> list[tuple[str, Any, Any]]:
    out: list[tuple[str, Any, Any]] = []
    for name in _PLAIN:
        old, new = getattr(before, name), getattr(after, name)
        if old != new:
            out.append((name, _value(old), _value(new)))
    if before.quantity != after.quantity:
        out.append(("quantity", views.qty(before.quantity), views.qty(after.quantity)))
    if _handling_text(before) != _handling_text(after):
        out.append(("handling_required", _handling_text(before), _handling_text(after)))
    key = lambda w: (w.date, w.start)  # noqa: E731
    if tuple(sorted(before.windows, key=key)) != tuple(sorted(after.windows, key=key)):
        out.append(("collection_windows", "; ".join(w.text() for w in before.windows), "; ".join(w.text() for w in after.windows)))
    return out


def update(session: Session, principal: Principal, request_id: uuid.UUID, expected_version: int, patch: dict[str, Any]) -> dict[str, Any]:
    """FR-CNM-04 edit. One transaction: the edit, version + 1, the edit record, T3 when the quantity now
    equals the matched quantity, P3 and the outbox rows; TR5 after commit. A no-op writes nothing."""
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)  # GR-06: account first; GR-03 re-read
        r = T.lock_request(uow.session, request_id)
        if r.owner_id != principal.id:
            raise AppError(ErrorCode.NOT_FOUND)
        status = rules.effective_status(r)
        if status != RequestStatus.OPEN:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)  # EXPIRED included
        if r.version != expected_version:
            raise AppError("REQUEST_CHANGED", current_version=r.version)
        before = rules.data_of(r, views.windows_of(uow.session, r.id))
        merged = RequestData(**{**before.__dict__, **patch})
        after = rules.validate_request(merged, stored=before, matched=r.matched_quantity,
                                       has_confirmed_match=rules.has_confirmed_match(uow.session, r.id))
        changes = _changes(before, after)
        if not changes:  # GR-08: a no-op changes nothing
            return {"request": views.request_out(uow.session, r, owner_view=True), "cancelled_proposals_count": 0}
        T.set_fields(r, after)
        r.version += 1
        r.updated_at = utcnow()
        T.replace_windows(uow.session, r, after.windows)
        edit = RequestEdit(request_id=r.id, actor_type=ActorType.ORGANIZATION.value, actor_id=principal.id)
        uow.session.add(edit)
        uow.session.flush()
        for name, old, new in changes:
            uow.session.add(RequestEditChange(edit_id=edit.id, field_name=name, old_value=old, new_value=new))
        uow.session.flush()
        if r.matched_quantity > 0 and rules.remaining(r) == 0:
            T.edited_to_matched(uow.session, r, principal.id)  # T3
        recipients = stubs.cancel_open_proposals_for_request(uow.session, r.id, "REQUEST_EDITED")  # P3, same transaction
        _send(uow.session, recipients)
        stubs.request_matching_for_request(uow.session, r.id)  # TR5
        uow.session.flush()
        return {"request": views.request_out(uow.session, r, owner_view=True), "cancelled_proposals_count": len(recipients)}


# ============================================================================== 5. close


def close(session: Session, principal: Principal, request_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    """FR-CNM-04 T6/T7: OPEN or MATCHED → CLOSED with P3; confirmed matches continue and each of their
    donors is told REQUEST_CLOSED_DONATION_CONTINUES."""
    text = (reason or "").strip() or None
    if text is not None and len(text) > 500:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "LENGTH_INVALID")])
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)
        r = T.lock_request(uow.session, request_id)
        if r.owner_id != principal.id:
            raise AppError(ErrorCode.NOT_FOUND)
        T.close(uow.session, r, principal.id, text)
        recipients = stubs.cancel_open_proposals_for_request(uow.session, r.id, "REQUEST_CLOSED")  # P3
        _send(uow.session, recipients)
        donors = uow.session.execute(
            select(RequestMatchEntry.match_id, Offer.owner_id).join(Offer, Offer.id == RequestMatchEntry.offer_id)
            .where(RequestMatchEntry.request_id == r.id, RequestMatchEntry.state == EntryState.CONFIRMED.value)
            .order_by(RequestMatchEntry.created_at)
        ).all()
        for match_id, donor_id in donors:
            na.notify(uow.session, [donor_id], na.EventCode.REQUEST_CLOSED_DONATION_CONTINUES,
                      {"item_name": r.item_name, "category": r.category}, ("MATCH", match_id))
        uow.session.flush()
        return {"request": views.request_out(uow.session, r, owner_view=True), "cancelled_proposals_count": len(recipients)}
