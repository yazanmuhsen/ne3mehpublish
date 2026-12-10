"""Module 2.3 service (docs/contracts/aidie.md): endpoints 1–10. The worker is jobs.py.

Owner-only everywhere: another donor's extraction or Draft is NOT_FOUND; administrators are refused
by role (they never see descriptions, extractions or Drafts). Drafts are 2.2 offer rows (T2–T4).
"""

from __future__ import annotations

import uuid
from dataclasses import replace
from typing import Any

from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.db import conditional_update, lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules.aidie import views
from app.modules.aidie.models import AiExtraction, DraftFieldHint, DraftItem, ExtractionStatus
from app.modules.dcm import rules as offer_rules, transitions as T
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.dcm.rules import OfferData
from app.modules.dcm.views import windows_of

DESCRIPTION_REQUIRED = "DESCRIPTION_REQUIRED"  # C2: field codes
DESCRIPTION_TOO_LONG = "DESCRIPTION_TOO_LONG"


# ============================================================================== 1. submit


def check_description(text: str | None) -> str:
    if text is None or not text.strip():
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("description", DESCRIPTION_REQUIRED)])
    if len(text) > 1000:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("description", DESCRIPTION_TOO_LONG)])
    return text  # stored verbatim (FR-AIDIE-01): not trimmed, not translated


def submit(session: Session, principal: Principal, client_request_id: uuid.UUID, description: str | None) -> tuple[dict[str, Any], bool]:
    """FR-AIDIE-01: PROCESSING at once; the worker continues even if the app closes. (extraction, created)."""
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            lock_account_for_update(uow.session, principal.id)  # GR-03: still Approved
            existing = uow.session.execute(
                select(AiExtraction).where(AiExtraction.owner_id == principal.id, AiExtraction.client_request_id == client_request_id)
            ).scalar_one_or_none()
            if existing is not None:
                return views.extraction_out(uow.session, existing), False
            text = check_description(description)
            now = utcnow()
            e = AiExtraction(owner_id=principal.id, client_request_id=client_request_id, description_text=text,
                             status=ExtractionStatus.PROCESSING.value, attempts=1, processing_started_at=now, updated_at=now)
            uow.session.add(e)
            uow.session.flush()
            return views.extraction_out(uow.session, e), True
    except IntegrityError as exc:  # the same client_request_id at the same moment
        if "ai_extraction_client_request_uq" not in str(exc.orig):
            raise
        session.rollback()
        e = session.execute(
            select(AiExtraction).where(AiExtraction.owner_id == principal.id, AiExtraction.client_request_id == client_request_id)
        ).scalar_one()
        return views.extraction_out(session, e), False


# ============================================================================== 2–5. extractions


ATTENTION = (ExtractionStatus.PROCESSING.value, ExtractionStatus.FAILED.value, ExtractionStatus.NO_ITEMS.value)


def attention(session: Session, principal: Principal, status: ExtractionStatus | None, page: int) -> dict[str, Any]:
    base = select(AiExtraction).where(AiExtraction.owner_id == principal.id,
                                      AiExtraction.status.in_([status.value] if status else ATTENTION))
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(AiExtraction.created_at.desc(), AiExtraction.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [views.attention_item(e) for e in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def _own_extraction(session: Session, principal: Principal, extraction_id: uuid.UUID, *, lock: bool = False) -> AiExtraction:
    e = (lock_in_order(session, [(AiExtraction, extraction_id)])[(AiExtraction, extraction_id)] if lock
         else session.get(AiExtraction, extraction_id))
    if e is None or e.owner_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    return e


def extraction_detail(session: Session, principal: Principal, extraction_id: uuid.UUID) -> dict[str, Any]:
    return views.extraction_detail(session, _own_extraction(session, principal, extraction_id))


def discard(session: Session, principal: Principal, extraction_id: uuid.UUID) -> None:
    """BR-AIDIE-03: FAILED or NO_ITEMS → deleted (with its description)."""
    session.rollback()
    with unit_of_work(session) as uow:
        e = _own_extraction(uow.session, principal, extraction_id, lock=True)
        if e.status not in (ExtractionStatus.FAILED, ExtractionStatus.NO_ITEMS):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=e.status)
        uow.session.delete(e)


def retry(session: Session, principal: Principal, extraction_id: uuid.UUID) -> dict[str, Any]:
    """FR-AIDIE-06 Try again: FAILED only → PROCESSING, attempts + 1 (a late answer to an older attempt is ignored)."""
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)
        e = _own_extraction(uow.session, principal, extraction_id, lock=True)
        now = utcnow()
        if not conditional_update(uow.session, AiExtraction, AiExtraction.id == e.id, AiExtraction.status == ExtractionStatus.FAILED.value,
                                  status=ExtractionStatus.PROCESSING.value, failure_code=None, attempts=AiExtraction.attempts + 1,
                                  processing_started_at=now, worker_lease_until=None, updated_at=now):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=e.status)
        uow.session.refresh(e)
        return views.extraction_out(uow.session, e)


# ============================================================================== 6–10. Drafts


def list_drafts(session: Session, principal: Principal, page: int) -> dict[str, Any]:
    base = (select(Offer, DraftItem, AiExtraction)
            .join(DraftItem, DraftItem.offer_id == Offer.id).join(AiExtraction, AiExtraction.id == DraftItem.extraction_id)
            .where(Offer.owner_id == principal.id, Offer.status == OfferStatus.DRAFT.value))
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(AiExtraction.created_at.desc(), DraftItem.position)
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).all()
    return {"items": [views.draft_list_item(session, o, di) for o, di, _ in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def _own_draft(session: Session, principal: Principal, draft_id: uuid.UUID, *, lock: bool = False) -> Offer:
    o = T.lock_offer(session, draft_id) if lock else session.get(Offer, draft_id)
    if o is None or o.owner_id != principal.id or o.status != OfferStatus.DRAFT:
        raise AppError(ErrorCode.NOT_FOUND)  # a confirmed Draft is an offer now: not a Draft any more
    return o


def draft_detail(session: Session, principal: Principal, draft_id: uuid.UUID) -> dict[str, Any]:
    o = _own_draft(session, principal, draft_id)
    e = session.get(AiExtraction, o.ai_source_id)
    return {"draft": views.draft_out(session, o), "description_text": e.description_text, "more_items_found": e.more_items_found}


def check_draft_formats(data: OfferData) -> None:
    """FR-AIDIE-06: format checks only (the full rules apply at confirmation)."""
    errors: list[FieldError] = []
    if data.item_name is not None and not 2 <= len(data.item_name.strip()) <= 100:
        errors.append(FieldError("item_name", FieldCode.LENGTH_INVALID))
    q = data.quantity
    if q is not None:
        if offer_rules._decimals(q) > 2 or (data.unit in offer_rules.WHOLE_UNITS and offer_rules._decimals(q) > 0):
            errors.append(FieldError("quantity", FieldCode.INVALID_FORMAT))
        elif not 0 < q <= 100000:
            errors.append(FieldError("quantity", FieldCode.VALUE_OUT_OF_RANGE))
    if data.notes is not None and len(data.notes.strip()) > 500:
        errors.append(FieldError("notes", FieldCode.LENGTH_INVALID))
    if data.pickup_address_text is not None and len(data.pickup_address_text.strip()) > 200:
        errors.append(FieldError("pickup_address_text", FieldCode.LENGTH_INVALID))
    # The order of the two availability dates is a format of the pair (the table refuses the opposite order);
    # whether they are still in the future is checked at confirmation (FR-DCM-02, Q-19, Q-20).
    if data.availability_start is not None and data.availability_end is not None and data.availability_end < data.availability_start:
        errors.append(FieldError("availability_end", FieldCode.VALUE_OUT_OF_RANGE))
    if len(data.windows) > 10:
        errors.append(FieldError("collection_windows", FieldCode.VALUE_OUT_OF_RANGE))
    for i, w in enumerate(data.windows[:10]):
        if not w.end > w.start:
            errors.append(FieldError(f"collection_windows[{i}].end_time", FieldCode.VALUE_OUT_OF_RANGE))
    if errors:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=errors)


def _drop_changed_hints(session: Session, offer_id: uuid.UUID, before: OfferData, after: OfferData) -> None:
    """A field the donor changes is no longer "Suggested by AI" (FR-AIDIE-03): its hint goes."""
    changed = [f for f in ("item_name", "quantity", "unit", "category", "expiry_date", "notes") if getattr(before, f) != getattr(after, f)]
    if changed:
        session.execute(delete(DraftFieldHint).where(DraftFieldHint.offer_id == offer_id, DraftFieldHint.field.in_(changed)))


def save_draft(session: Session, principal: Principal, draft_id: uuid.UUID, expected_version: int, patch: dict[str, Any]) -> dict[str, Any]:
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)
        o = _own_draft(uow.session, principal, draft_id, lock=True)
        if o.version != expected_version:
            raise AppError("OFFER_CHANGED", current_version=o.version)
        before = offer_rules.data_of(o, windows_of(uow.session, o.id))
        after = OfferData(**{**before.__dict__, **patch})
        check_draft_formats(after)
        after = replace(after, item_name=(after.item_name or "").strip() or None,
                                    notes=(after.notes or "").strip() or None,
                                    pickup_address_text=(after.pickup_address_text or "").strip() or None)
        if after == before:
            return {"draft": views.draft_out(uow.session, o)}  # GR-08: a no-op changes nothing
        T._set_fields(o, after)
        T.replace_windows(uow.session, o, after.windows)
        _drop_changed_hints(uow.session, o.id, before, after)
        o.version += 1
        o.updated_at = utcnow()
        uow.session.flush()
        return {"draft": views.draft_out(uow.session, o)}


def delete_draft(session: Session, principal: Principal, draft_id: uuid.UUID) -> dict[str, Any]:
    """PFR-AIDIE-01 / FR-AIDIE-05: the description goes with the last Draft when no offer comes from it."""
    session.rollback()
    with unit_of_work(session) as uow:
        extraction_id = _own_draft(uow.session, principal, draft_id).ai_source_id
        T.delete_draft(uow.session, principal.id, draft_id)  # T4: locks the offer first (GR-06: offer before other rows)
        uow.session.flush()
        e = lock_in_order(uow.session, [(AiExtraction, extraction_id)])[(AiExtraction, extraction_id)]
        others = uow.session.execute(select(func.count()).select_from(Offer).where(Offer.ai_source_id == extraction_id)).scalar_one()
        description_deleted = others == 0
        if description_deleted:
            uow.session.delete(e)
        return {"deleted": True, "description_deleted": description_deleted}


def confirm_draft(session: Session, principal: Principal, draft_id: uuid.UUID, expected_version: int, patch: dict[str, Any]) -> dict[str, Any]:
    """FR-AIDIE-03: 2.2 confirmDraft (every creation rule, T3, same id, TR2) in one transaction; on any
    error nothing changes and the field errors are returned."""
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)
        o = _own_draft(uow.session, principal, draft_id, lock=True)
        before = offer_rules.data_of(o, windows_of(uow.session, o.id))
        data = OfferData(**{**before.__dict__, **patch})
        offer = T.confirm_draft(uow.session, principal.id, draft_id, data, expected_version)
        uow.session.execute(delete(DraftFieldHint).where(DraftFieldHint.offer_id == offer.id))
        uow.session.execute(delete(DraftItem).where(DraftItem.offer_id == offer.id))
        uow.session.flush()
        from app.modules.dcm import views as offer_views

        return {"offer": offer_views.offer_out(uow.session, offer, owner_view=True)}
