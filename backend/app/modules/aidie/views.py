"""Module 2.3 response shapes (docs/contracts/aidie.md). Quantities are decimal strings (C1)."""

from __future__ import annotations

from typing import Any

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.modules.aidie.models import AiExtraction, DraftFieldHint, DraftItem
from app.modules.dcm import rules as offer_rules
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.dcm.views import handling_out, qty, window_out, windows_of


def extraction_out(session: Session, e: AiExtraction) -> dict[str, Any]:
    drafts = session.execute(select(func.count()).select_from(DraftItem).where(DraftItem.extraction_id == e.id)).scalar_one()
    return {"id": e.id, "status": e.status, "failure_code": e.failure_code, "attempts": e.attempts,
            "more_items_found": e.more_items_found, "drafts_count": drafts, "created_at": e.created_at, "updated_at": e.updated_at}


def attention_item(e: AiExtraction) -> dict[str, Any]:
    return {"id": e.id, "status": e.status, "failure_code": e.failure_code, "attempts": e.attempts,
            "description_preview": e.description_text[:100], "created_at": e.created_at}


def _summary(o: Offer, position: int) -> dict[str, Any]:
    return {"id": o.id, "position": position, "item_name": o.item_name, "quantity": qty(o.quantity), "unit": o.unit, "category": o.category}


def extraction_detail(session: Session, e: AiExtraction) -> dict[str, Any]:
    drafts = session.execute(
        select(Offer, DraftItem.position).join(DraftItem, DraftItem.offer_id == Offer.id)
        .where(DraftItem.extraction_id == e.id, Offer.status == OfferStatus.DRAFT.value).order_by(DraftItem.position)
    ).all()
    offers = session.execute(
        select(Offer).where(Offer.ai_source_id == e.id, Offer.status != OfferStatus.DRAFT.value).order_by(Offer.created_at, Offer.id)
    ).scalars()
    return {
        "extraction": extraction_out(session, e),
        "description_text": e.description_text,
        "drafts": [_summary(o, p) for o, p in drafts],
        "offers": [{"id": o.id, "item_name": o.item_name, "status": offer_rules.effective_status(o)} for o in offers],
    }


def hints_of(session: Session, offer_id: Any) -> dict[str, str]:
    return dict(session.execute(select(DraftFieldHint.field, DraftFieldHint.hint).where(DraftFieldHint.offer_id == offer_id)).all())


def incomplete(session: Session, o: Offer) -> bool:
    """The 2.2 creation rules would refuse the Draft now ("needs details" in My drafts)."""
    return bool(offer_rules.check_offer(offer_rules.data_of(o, windows_of(session, o.id))))


def draft_out(session: Session, o: Offer) -> dict[str, Any]:
    position = session.execute(select(DraftItem.position).where(DraftItem.offer_id == o.id)).scalar_one()
    return {
        "id": o.id, "status": o.status, "origin": o.origin, "version": o.version, "ai_source_id": o.ai_source_id, "position": position,
        "item_name": o.item_name, "category": o.category, "quantity": qty(o.quantity), "unit": o.unit, "expiry_date": o.expiry_date,
        "availability_start": o.availability_start, "availability_end": o.availability_end, "notes": o.notes,
        "pickup_address_text": o.pickup_address_text, "pickup_latitude": o.pickup_latitude, "pickup_longitude": o.pickup_longitude,
        "handling": handling_out(o), "collection_windows": [window_out(w) for w in windows_of(session, o.id)],
        "field_hints": hints_of(session, o.id), "created_at": o.created_at, "updated_at": o.updated_at,
    }


def draft_list_item(session: Session, o: Offer, di: DraftItem) -> dict[str, Any]:
    return {"id": o.id, "item_name": o.item_name, "quantity": qty(o.quantity), "unit": o.unit, "category": o.category,
            "ai_source_id": o.ai_source_id, "position": di.position, "incomplete": incomplete(session, o), "created_at": o.created_at}
