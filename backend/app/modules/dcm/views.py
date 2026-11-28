"""Module 2.2 response shapes (docs/contracts/dcm.md). Quantities are decimal strings (C1)."""

from __future__ import annotations

import uuid
from datetime import date
from decimal import Decimal
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.audit import ActorType
from app.core.auth.models import Account
from app.modules.dcm import rules, stubs
from app.modules.dcm.models import Offer, OfferEdit, OfferEditChange, OfferPhoto, OfferStatus, OfferStatusLog, OfferWindow


def qty(q: Decimal | None) -> str | None:
    return None if q is None else f"{q:.2f}"


def photo_url(offer_id: uuid.UUID, photo_id: uuid.UUID) -> str:
    return f"/api/v1/offers/{offer_id}/photos/{photo_id}/file"


def windows_of(session: Session, offer_id: uuid.UUID) -> list[OfferWindow]:
    return list(session.execute(
        select(OfferWindow).where(OfferWindow.offer_id == offer_id, OfferWindow.removed_at.is_(None))
        .order_by(OfferWindow.date, OfferWindow.start_time, OfferWindow.id)
    ).scalars())


def active_photos(session: Session, offer_id: uuid.UUID) -> list[OfferPhoto]:
    return list(session.execute(
        select(OfferPhoto).where(OfferPhoto.offer_id == offer_id, OfferPhoto.removed_at.is_(None))
        .order_by(OfferPhoto.created_at, OfferPhoto.id)
    ).scalars())


def window_out(w: OfferWindow) -> dict[str, Any]:
    return {"id": w.id, "date": w.date.isoformat(), "start_time": f"{w.start_time:%H:%M}", "end_time": f"{w.end_time:%H:%M}"}


def handling_out(o: Offer) -> dict[str, bool | None]:
    return {"refrigerated": o.handling_refrigerated, "sealed_packaging": o.handling_sealed_packaging,
            "fits_passenger_car": o.handling_fits_passenger_car}


def allowed_actions(status: str) -> list[str]:
    """The owner's actions for an effective status (the app only shows them; the backend decides)."""
    if status == OfferStatus.AVAILABLE:
        return ["EDIT", "CANCEL", "ADD_PHOTO", "REMOVE_PHOTO"]
    if status == OfferStatus.MATCHED:
        return ["CANCEL"]
    return []


def offer_out(session: Session, o: Offer, *, owner_view: bool, today: date | None = None) -> dict[str, Any]:
    """The owner / administrator view (includes the pickup)."""
    status = rules.effective_status(o, today)
    match = stubs.confirmed_match_for_offer(session, o.id)
    return {
        "id": o.id, "owner_id": o.owner_id, "status": status, "origin": o.origin, "version": o.version,
        "item_name": o.item_name, "category": o.category, "quantity": qty(o.quantity), "unit": o.unit,
        "expiry_date": o.expiry_date, "availability_start": o.availability_start, "availability_end": o.availability_end,
        "notes": o.notes, "handling": handling_out(o),
        "pickup_address_text": o.pickup_address_text, "pickup_latitude": o.pickup_latitude, "pickup_longitude": o.pickup_longitude,
        "collection_windows": [window_out(w) for w in windows_of(session, o.id)],
        "photos": [{"id": p.id, "url": photo_url(o.id, p.id)} for p in active_photos(session, o.id)],
        "pending_proposals_count": stubs.count_open_proposals(session, o.id),
        "match_id": match.id if match else None,
        "ai_source_id": o.ai_source_id,
        "allowed_actions": allowed_actions(status) if owner_view else [],
        "created_at": o.created_at, "updated_at": o.updated_at,
    }


def offer_list_item(session: Session, o: Offer, today: date) -> dict[str, Any]:
    photos = active_photos(session, o.id)
    return {
        "id": o.id, "item_name": o.item_name, "quantity": qty(o.quantity), "unit": o.unit, "category": o.category,
        "status": rules.effective_status(o, today), "availability_end": o.availability_end,
        "first_photo_url": photo_url(o.id, photos[0].id) if photos else None, "created_at": o.created_at,
    }


def offer_public_out(session: Session, o: Offer, today: date | None = None) -> dict[str, Any]:
    """OfferPublic (PFR-DCM-02): no pickup text or pin. Used by 2.5's browse and proposals."""
    return {
        "id": o.id, "item_name": o.item_name, "quantity": qty(o.quantity), "unit": o.unit, "category": o.category,
        "status": rules.effective_status(o, today), "expiry_date": o.expiry_date, "availability_start": o.availability_start,
        "availability_end": o.availability_end, "notes": o.notes, "handling": handling_out(o),
        "collection_windows": [window_out(w) for w in windows_of(session, o.id)],
        "photos": [{"id": p.id, "url": photo_url(o.id, p.id)} for p in active_photos(session, o.id)],
    }


def history_out(session: Session, o: Offer) -> dict[str, Any]:
    """Status changes and edit records, newest first, with actor names (GR-10)."""
    logs = list(session.execute(
        select(OfferStatusLog).where(OfferStatusLog.offer_id == o.id).order_by(OfferStatusLog.created_at.desc(), OfferStatusLog.id)
    ).scalars())
    edits = list(session.execute(
        select(OfferEdit).where(OfferEdit.offer_id == o.id).order_by(OfferEdit.created_at.desc(), OfferEdit.id)
    ).scalars())
    actor_ids = {x.actor_id for x in [*logs, *edits] if x.actor_id is not None}
    names = dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(actor_ids))).all()) if actor_ids else {}

    def name(actor_type: str, actor_id: uuid.UUID | None) -> str:
        return "System" if actor_type == ActorType.SYSTEM.value else names.get(actor_id, "")

    changes: dict[uuid.UUID, list[OfferEditChange]] = {}
    if edits:
        for c in session.execute(select(OfferEditChange).where(OfferEditChange.edit_id.in_([e.id for e in edits]))
                                 .order_by(OfferEditChange.id)).scalars():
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
    "item_name", "category", "quantity", "unit", "expiry_date", "availability_start", "availability_end", "notes",
    "pickup_address_text", "pickup_latitude", "pickup_longitude", "handling", "collection_windows", "photo"))}
