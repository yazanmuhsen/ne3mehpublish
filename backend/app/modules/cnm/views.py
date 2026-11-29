"""Module 2.4 response shapes (docs/contracts/cnm.md). Quantities are decimal strings (C1)."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.audit import ActorType
from app.core.auth.models import Account
from app.modules.cnm import rules, stubs
from app.modules.cnm.models import (
    Request, RequestEdit, RequestEditChange, RequestMatchEntry, RequestStatus, RequestStatusLog, RequestWindow,
)
from app.modules.dcm.views import qty


def windows_of(session: Session, request_id: uuid.UUID) -> list[RequestWindow]:
    return list(session.execute(
        select(RequestWindow).where(RequestWindow.request_id == request_id, RequestWindow.removed_at.is_(None))
        .order_by(RequestWindow.date, RequestWindow.start_time, RequestWindow.id)
    ).scalars())


def window_out(w: RequestWindow) -> dict[str, Any]:
    return {"id": w.id, "date": w.date.isoformat(), "start_time": f"{w.start_time:%H:%M}", "end_time": f"{w.end_time:%H:%M}"}


def handling_out(r: Request) -> dict[str, bool]:
    return {"refrigerated": r.req_refrigerated, "sealed_packaging": r.req_sealed_packaging,
            "fits_passenger_car": r.req_fits_passenger_car}


def entries_of(session: Session, request_id: uuid.UUID) -> list[RequestMatchEntry]:
    return list(session.execute(
        select(RequestMatchEntry).where(RequestMatchEntry.request_id == request_id)
        .order_by(RequestMatchEntry.created_at.desc(), RequestMatchEntry.id)
    ).scalars())


def entry_out(e: RequestMatchEntry) -> dict[str, Any]:
    return {"match_id": e.match_id, "offer_id": e.offer_id, "offer_quantity": qty(e.offer_quantity), "offer_unit": e.offer_unit,
            "counted_quantity": qty(e.counted_quantity), "state": e.state}


def allowed_actions(status: str) -> list[str]:
    if status == RequestStatus.OPEN:
        return ["EDIT", "CLOSE"]
    if status == RequestStatus.MATCHED:
        return ["CLOSE"]
    return []


def request_out(session: Session, r: Request, *, owner_view: bool, today: date | None = None) -> dict[str, Any]:
    """The owner / administrator view (includes the address). Never contact details (PFR-CNM-02)."""
    status = rules.effective_status(r, today)
    return {
        "id": r.id, "owner_id": r.owner_id, "status": status, "version": r.version,
        "item_name": r.item_name, "category": r.category, "quantity": qty(r.quantity), "unit": r.unit,
        "matched_quantity": qty(r.matched_quantity), "remaining_quantity": qty(rules.remaining(r)),
        "urgency": r.urgency, "needed_by": r.needed_by, "open_until": r.open_until, "notes": r.notes,
        "address_text": r.address_text, "latitude": r.latitude, "longitude": r.longitude,
        "handling_required": handling_out(r),
        "collection_windows": [window_out(w) for w in windows_of(session, r.id)],
        "matches": [entry_out(e) for e in entries_of(session, r.id)],
        "pending_proposals_count": stubs.count_open_proposals_for_request(session, r.id),
        "allowed_actions": allowed_actions(status) if owner_view else [],
        "created_at": r.created_at, "updated_at": r.updated_at,
    }


def request_list_item(r: Request, today: date) -> dict[str, Any]:
    return {
        "id": r.id, "item_name": r.item_name, "category": r.category, "quantity": qty(r.quantity),
        "remaining_quantity": qty(rules.remaining(r)), "unit": r.unit, "urgency": r.urgency,
        "status": rules.effective_status(r, today), "open_until": r.open_until, "created_at": r.created_at,
    }


def request_public_out(session: Session, r: Request, today: date | None = None) -> dict[str, Any]:
    """RequestPublic (PFR-CNM-02): no address text, no pin, no contacts."""
    return {
        "id": r.id, "item_name": r.item_name, "category": r.category, "quantity": qty(r.quantity), "unit": r.unit,
        "remaining_quantity": qty(rules.remaining(r)), "urgency": r.urgency, "needed_by": r.needed_by,
        "open_until": r.open_until, "notes": r.notes, "status": rules.effective_status(r, today),
        "handling_required": handling_out(r),
        "collection_windows": [window_out(w) for w in windows_of(session, r.id)],
    }


def history_out(session: Session, r: Request) -> dict[str, Any]:
    """Status changes and edit records, newest first, with actor names (GR-10). Same shape as 2.2."""
    logs = list(session.execute(
        select(RequestStatusLog).where(RequestStatusLog.request_id == r.id)
        .order_by(RequestStatusLog.created_at.desc(), RequestStatusLog.id)
    ).scalars())
    edits = list(session.execute(
        select(RequestEdit).where(RequestEdit.request_id == r.id).order_by(RequestEdit.created_at.desc(), RequestEdit.id)
    ).scalars())
    actor_ids = {x.actor_id for x in [*logs, *edits] if x.actor_id is not None}
    names = dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(actor_ids))).all()) if actor_ids else {}

    def name(actor_type: str, actor_id: uuid.UUID | None) -> str:
        return "System" if actor_type == ActorType.SYSTEM.value else names.get(actor_id, "")

    changes: dict[uuid.UUID, list[RequestEditChange]] = {}
    if edits:
        for c in session.execute(select(RequestEditChange).where(RequestEditChange.edit_id.in_([e.id for e in edits]))
                                 .order_by(RequestEditChange.id)).scalars():
            changes.setdefault(c.edit_id, []).append(c)

    def text(v: Any) -> str | None:
        return None if v is None else str(v)

    return {
        "status_history": [
            {"event": x.event, "from_status": x.from_status, "to_status": x.to_status, "actor_type": x.actor_type,
             "actor_name": name(x.actor_type, x.actor_id), "reason": x.reason, "cancel_reason": None, "at": x.created_at}
            for x in logs
        ],
        "edit_history": [
            {"at": e.created_at, "actor_type": e.actor_type, "actor_name": name(e.actor_type, e.actor_id),
             "changes": [{"field": c.field_name, "old_value": text(c.old_value), "new_value": text(c.new_value)}
                         for c in sorted(changes.get(e.id, []), key=lambda c: _FIELD_ORDER.get(c.field_name, 99))]}
            for e in edits
        ],
    }


_FIELD_ORDER = {f: i for i, f in enumerate((
    "item_name", "category", "quantity", "unit", "urgency", "needed_by", "open_until", "notes",
    "address_text", "latitude", "longitude", "handling_required", "collection_windows"))}
