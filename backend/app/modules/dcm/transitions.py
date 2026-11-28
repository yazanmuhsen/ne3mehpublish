"""BR-DCM-09: the offer status machine (T1–T14), the only code that changes offer.status.

Every function runs inside the caller's transaction: it locks the offer (GR-06 order: callers lock
the account first when they need it), checks the *effective* status (GR-09), changes it with a
conditional update (GR-08: exactly one competing action wins) and writes the status log (GR-10).
Any move not listed here is refused with INVALID_STATUS (current_status).
"""

from __future__ import annotations

import uuid
from collections.abc import Iterable

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_status_log
from app.core.clock import amman_now, utcnow
from app.core.db import conditional_update, lock_in_order
from app.core.errors import AppError, ErrorCode
from app.modules.dcm import rules, stubs
from app.modules.dcm.models import Offer, OfferEvent, OfferStatus, OfferStatusLog, OfferWindow, Origin
from app.modules.dcm.rules import OfferData


def lock_offer(session: Session, offer_id: uuid.UUID) -> Offer:
    offer = lock_in_order(session, [(Offer, offer_id)])[(Offer, offer_id)]
    if offer is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return offer


def _refuse(offer: Offer) -> AppError:
    return AppError(ErrorCode.INVALID_STATUS, current_status=rules.effective_status(offer))


def _move(session: Session, offer: Offer, allowed: Iterable[OfferStatus], to: OfferStatus, event: OfferEvent,
          actor_type: ActorType, actor_id: uuid.UUID | None, reason: str | None = None) -> None:
    """Conditional update from the offer's current (effective) status; logs the change."""
    current = rules.effective_status(offer)
    if current not in {s.value for s in allowed}:
        raise _refuse(offer)
    stored = offer.status
    where = [Offer.id == offer.id, Offer.status == stored]
    if current == OfferStatus.AVAILABLE:
        where.append(Offer.availability_end >= amman_now().date())  # still effectively AVAILABLE at write time
    if not conditional_update(session, Offer, *where, status=to.value, updated_at=utcnow()):
        session.refresh(offer)
        raise _refuse(offer)
    session.refresh(offer)
    write_status_log(session, OfferStatusLog, offer_id=offer.id, from_status=current, to_status=to.value, event=event.value,
                     actor_type=actor_type, actor_id=actor_id, reason=reason)


# ---- T1 / T6 / T9 / T7: owned by this module's endpoints and job --------------------------------------------


def log_created(session: Session, offer: Offer, owner_id: uuid.UUID) -> None:
    """T1: new → AVAILABLE, by the donor."""
    write_status_log(session, OfferStatusLog, offer_id=offer.id, from_status=None, to_status=OfferStatus.AVAILABLE.value,
                     event=OfferEvent.CREATED.value, actor_type=ActorType.ORGANIZATION, actor_id=owner_id)


def cancel_by_donor(session: Session, offer: Offer, donor_id: uuid.UUID, reason: str | None) -> str:
    """T6 (AVAILABLE) / T9 (MATCHED) → CANCELLED, optional reason. Returns the status it left."""
    current = rules.effective_status(offer)
    _move(session, offer, (OfferStatus.AVAILABLE, OfferStatus.MATCHED), OfferStatus.CANCELLED, OfferEvent.CANCELLED,
          ActorType.ORGANIZATION, donor_id, reason)
    return current


def expire(session: Session, offer: Offer) -> bool:
    """T7: a stored AVAILABLE past its end date → EXPIRED (SYSTEM). False when already recorded."""
    if offer.status != OfferStatus.AVAILABLE or rules.effective_status(offer) != OfferStatus.EXPIRED:
        return False
    if not conditional_update(session, Offer, Offer.id == offer.id, Offer.status == OfferStatus.AVAILABLE.value,
                              status=OfferStatus.EXPIRED.value, updated_at=utcnow()):
        return False
    session.refresh(offer)
    write_status_log(session, OfferStatusLog, offer_id=offer.id, from_status=OfferStatus.AVAILABLE.value,
                     to_status=OfferStatus.EXPIRED.value, event=OfferEvent.EXPIRED.value, actor_type=ActorType.SYSTEM, actor_id=None)
    return True


# ---- T2–T4: Drafts (used by 2.3) ----------------------------------------------------------------------------


def _set_fields(offer: Offer, data: OfferData) -> None:
    for name in ("item_name", "category", "quantity", "unit", "expiry_date", "availability_start", "availability_end", "notes",
                 "pickup_address_text", "pickup_latitude", "pickup_longitude", "handling_refrigerated",
                 "handling_sealed_packaging", "handling_fits_passenger_car"):
        setattr(offer, name, getattr(data, name))


def replace_windows(session: Session, offer: Offer, windows: tuple[rules.WindowData, ...]) -> None:
    """Replace the offer's windows; a window equal to an existing one keeps its row (and id)."""
    existing = list(session.execute(
        select(OfferWindow).where(OfferWindow.offer_id == offer.id, OfferWindow.removed_at.is_(None))
    ).scalars())
    keep: set[uuid.UUID] = set()
    for w in windows:
        same = next((x for x in existing if x.id not in keep and (x.date, x.start_time, x.end_time) == (w.date, w.start, w.end)), None)
        if same is not None:
            keep.add(same.id)
        else:
            session.add(OfferWindow(offer_id=offer.id, date=w.date, start_time=w.start, end_time=w.end))
    now = utcnow()
    for x in existing:
        if x.id not in keep:
            x.removed_at = now  # kept as history (GR-11); the edit record lists the old windows


def create_draft(session: Session, owner_id: uuid.UUID, data: OfferData, ai_source_id: uuid.UUID) -> Offer:
    """T2: new → DRAFT from an AI extraction (not logged). Fields may be empty."""
    offer = Offer(owner_id=owner_id, status=OfferStatus.DRAFT.value, origin=Origin.AI.value, ai_source_id=ai_source_id)
    _set_fields(offer, data)
    session.add(offer)
    session.flush()
    replace_windows(session, offer, data.windows)
    return offer


def confirm_draft(session: Session, owner_id: uuid.UUID, offer_id: uuid.UUID, data: OfferData, expected_version: int) -> Offer:
    """T3: DRAFT → AVAILABLE by the donor, only with every creation rule passing (FR-DCM-05). Logged."""
    offer = lock_offer(session, offer_id)
    if offer.owner_id != owner_id:
        raise AppError(ErrorCode.NOT_FOUND)
    if offer.status != OfferStatus.DRAFT:
        raise _refuse(offer)
    if offer.version != expected_version:
        raise AppError("OFFER_CHANGED", current_version=offer.version)
    clean = rules.validate_offer_for_publish(data)
    _set_fields(offer, clean)
    replace_windows(session, offer, clean.windows)
    if not conditional_update(session, Offer, Offer.id == offer.id, Offer.status == OfferStatus.DRAFT.value,
                              status=OfferStatus.AVAILABLE.value, version=Offer.version + 1, updated_at=utcnow()):
        raise _refuse(offer)
    session.refresh(offer)
    write_status_log(session, OfferStatusLog, offer_id=offer.id, from_status=OfferStatus.DRAFT.value,
                     to_status=OfferStatus.AVAILABLE.value, event=OfferEvent.CONFIRMED_FROM_DRAFT.value,
                     actor_type=ActorType.ORGANIZATION, actor_id=owner_id)
    stubs.request_matching_for_offer(session, offer.id)  # TR1
    return offer


def delete_draft(session: Session, owner_id: uuid.UUID, offer_id: uuid.UUID) -> None:
    """T4: a Draft and its windows are deleted (GR-11 allows deleting Drafts). Not logged."""
    offer = lock_offer(session, offer_id)
    if offer.owner_id != owner_id:
        raise AppError(ErrorCode.NOT_FOUND)
    if offer.status != OfferStatus.DRAFT:
        raise _refuse(offer)
    session.execute(delete(OfferWindow).where(OfferWindow.offer_id == offer.id))
    session.delete(offer)


# ---- T5: matching (used by 2.5) -----------------------------------------------------------------------------


def mark_matched(session: Session, offer_id: uuid.UUID, actor_id: uuid.UUID) -> bool:
    """T5: AVAILABLE → MATCHED when both parties accept, by the accepting account. False when the offer
    is no longer effectively AVAILABLE (an edit, cancellation or expiry won the race, AC-DCM-27)."""
    offer = lock_offer(session, offer_id)
    try:
        _move(session, offer, (OfferStatus.AVAILABLE,), OfferStatus.MATCHED, OfferEvent.MATCHED, ActorType.ORGANIZATION, actor_id)
    except AppError:
        return False
    return True


# ---- T8, T10–T14: donation progress (used by 2.7) --------------------------------------------------------------


def mark_collected(session: Session, offer_id: uuid.UUID, donor_id: uuid.UUID) -> Offer:
    """T8: MATCHED → COLLECTED when the donor confirms the handover."""
    offer = lock_offer(session, offer_id)
    _move(session, offer, (OfferStatus.MATCHED,), OfferStatus.COLLECTED, OfferEvent.COLLECTED, ActorType.ORGANIZATION, donor_id)
    return offer


def _admin_reason(actor_type: ActorType, reason: str | None) -> str | None:
    text = (reason or "").strip() or None
    if actor_type == ActorType.ADMIN and text is None:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[rules.FieldError("reason", "REASON_REQUIRED")])
    return text


def mark_under_review(session: Session, offer_id: uuid.UUID, actor_type: ActorType, actor_id: uuid.UUID | None,
                      reason: str | None = None) -> Offer:
    """T10 (MATCHED) / T12 (COLLECTED) → UNDER_REVIEW: time limit or conflict (SYSTEM), or an
    administrator handling a report (ADMIN, reason required, D-25)."""
    if actor_type not in (ActorType.SYSTEM, ActorType.ADMIN):
        raise AppError(ErrorCode.FORBIDDEN)
    text = _admin_reason(actor_type, reason)
    offer = lock_offer(session, offer_id)
    _move(session, offer, (OfferStatus.MATCHED, OfferStatus.COLLECTED), OfferStatus.UNDER_REVIEW, OfferEvent.UNDER_REVIEW,
          actor_type, actor_id, text)
    return offer


def mark_completed(session: Session, offer_id: uuid.UUID, actor_type: ActorType, actor_id: uuid.UUID | None,
                   reason: str | None = None) -> Offer:
    """T11: COLLECTED → COMPLETED when the charity confirms receipt (ORGANIZATION).
    T13: UNDER_REVIEW → COMPLETED for a missing confirmation without conflict (SYSTEM) or by an
    administrator (reason required)."""
    offer = lock_offer(session, offer_id)
    if actor_type == ActorType.ORGANIZATION:
        _move(session, offer, (OfferStatus.COLLECTED,), OfferStatus.COMPLETED, OfferEvent.COMPLETED, actor_type, actor_id)
    else:
        text = _admin_reason(actor_type, reason)
        _move(session, offer, (OfferStatus.UNDER_REVIEW,), OfferStatus.COMPLETED, OfferEvent.COMPLETED, actor_type, actor_id, text)
    return offer


def cancel_under_review(session: Session, offer_id: uuid.UUID, admin_id: uuid.UUID, reason: str | None) -> Offer:
    """T14: UNDER_REVIEW → CANCELLED by an administrator, reason required (outcome Failed collection)."""
    text = _admin_reason(ActorType.ADMIN, reason)
    offer = lock_offer(session, offer_id)
    _move(session, offer, (OfferStatus.UNDER_REVIEW,), OfferStatus.CANCELLED, OfferEvent.CANCELLED, ActorType.ADMIN, admin_id, text)
    return offer
