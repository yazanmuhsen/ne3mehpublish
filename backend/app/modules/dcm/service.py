"""Module 2.2 service (docs/contracts/dcm.md). Endpoints 1–9; the status machine is transitions.py.

State-changing calls lock in GR-06 order (account → offer), re-read the owner's status (GR-03),
check the effective status (GR-09), write logs/edit records (GR-10) and outbox rows (GR-07) in the
same transaction; matching requests (TR1/TR3) and notifications are delivered after commit.
"""

from __future__ import annotations

import uuid
from datetime import date
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import ActorType
from app.core.auth.models import Account, Role
from app.core.clock import amman_now, utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes
from app.core.files import ReceivedFile, StoredFile, store_file
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules import na
from app.modules.dcm import rules, stubs, transitions as T, views
from app.modules.dcm.models import EditKind, Offer, OfferEdit, OfferEditChange, OfferPhoto, OfferStatus, Origin
from app.modules.dcm.rules import OfferData, WindowData

register_error_codes(
    {"OFFER_CHANGED": 409, "PHOTO_LIMIT_REACHED": 409},
    {"OFFER_CHANGED": "The offer was changed by someone else.", "PHOTO_LIMIT_REACHED": "An offer has at most 5 photos."},
)

MAX_PHOTOS = 5


def _today() -> date:
    return amman_now().date()


def _send(session: Session, recipients: list[stubs.Recipient]) -> None:
    """P2/P4's counterparties are told after commit (2.8 outbox rows written now)."""
    for r in recipients:
        na.notify(session, [r.account_id], r.event, r.params, r.target)


# ============================================================================== 1. create


def create(session: Session, principal: Principal, client_request_id: uuid.UUID, data: OfferData) -> tuple[dict[str, Any], bool]:
    """FR-DCM-01..03, T1. Returns (offer, created). A repeated client_request_id returns the stored
    offer (GR-08), even if the new body differs."""
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            lock_account_for_update(uow.session, principal.id)  # GR-03: still Approved
            existing = uow.session.execute(
                select(Offer).where(Offer.owner_id == principal.id, Offer.client_request_id == client_request_id)
            ).scalar_one_or_none()
            if existing is not None:
                return views.offer_out(uow.session, existing, owner_view=True), False
            clean = rules.validate_offer_for_publish(data)
            offer = Offer(owner_id=principal.id, client_request_id=client_request_id, status=OfferStatus.AVAILABLE.value,
                          origin=Origin.MANUAL.value, version=1)
            T._set_fields(offer, clean)
            uow.session.add(offer)
            uow.session.flush()
            T.replace_windows(uow.session, offer, clean.windows)
            T.log_created(uow.session, offer, principal.id)
            stubs.request_matching_for_offer(uow.session, offer.id)  # TR1 (P8): a QUEUED run, processed after commit
            uow.session.flush()
            return views.offer_out(uow.session, offer, owner_view=True), True
    except IntegrityError as exc:  # the same client_request_id at the same moment: the other request won
        if "offer_client_request_uq" not in str(exc.orig):
            raise
        session.rollback()
        found = find_repeat(session, principal.id, client_request_id)
        if found is None:
            raise
        return found, False


def find_repeat(session: Session, owner_id: uuid.UUID, client_request_id: uuid.UUID) -> dict[str, Any] | None:
    """For a create that lost a unique race: the stored offer of that client_request_id."""
    offer = session.execute(
        select(Offer).where(Offer.owner_id == owner_id, Offer.client_request_id == client_request_id)
    ).scalar_one_or_none()
    return None if offer is None else views.offer_out(session, offer, owner_view=True)


# ============================================================================== 2–3. read


def list_mine(session: Session, principal: Principal, status: OfferStatus | None, page: int) -> dict[str, Any]:
    """PFR-DCM-01: own offers, no Drafts, effective-status filter, newest first, 20 per page."""
    today = _today()
    base = select(Offer).where(Offer.owner_id == principal.id, Offer.status != OfferStatus.DRAFT.value)
    if status is not None:
        base = base.where(rules.effective_status_matches(status, today))
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(Offer.created_at.desc(), Offer.id.desc()).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [views.offer_list_item(session, o, today) for o in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def _readable(session: Session, principal: Principal, offer_id: uuid.UUID) -> Offer:
    """Owner (any status) or an administrator (non-Draft); anything else → NOT_FOUND (GR-02)."""
    offer = session.get(Offer, offer_id)
    if offer is None or offer.status == OfferStatus.DRAFT:
        raise AppError(ErrorCode.NOT_FOUND)
    if principal.role == Role.ADMIN.value or offer.owner_id == principal.id:
        return offer
    raise AppError(ErrorCode.NOT_FOUND)


def detail(session: Session, principal: Principal, offer_id: uuid.UUID) -> dict[str, Any]:
    offer = _readable(session, principal, offer_id)
    return views.offer_out(session, offer, owner_view=offer.owner_id == principal.id)


def history(session: Session, principal: Principal, offer_id: uuid.UUID) -> dict[str, Any]:
    return views.history_out(session, _readable(session, principal, offer_id))


# ============================================================================== 4. edit


_TEXT_FIELDS = ("item_name", "category", "unit", "expiry_date", "availability_start", "availability_end", "notes",
                "pickup_address_text", "pickup_latitude", "pickup_longitude", "handling_refrigerated",
                "handling_sealed_packaging", "handling_fits_passenger_car")


def _value(v: Any) -> Any:
    if v is None:
        return None
    if hasattr(v, "isoformat"):
        return v.isoformat()
    return v


def _changes(before: OfferData, after: OfferData) -> list[tuple[str, Any, Any]]:
    out: list[tuple[str, Any, Any]] = []
    for name in _TEXT_FIELDS:
        old, new = getattr(before, name), getattr(after, name)
        if old != new:
            out.append((name, _value(old), _value(new)))
    if before.quantity != after.quantity:
        out.append(("quantity", views.qty(before.quantity), views.qty(after.quantity)))
    if tuple(sorted(before.windows, key=lambda w: (w.date, w.start))) != tuple(sorted(after.windows, key=lambda w: (w.date, w.start))):
        out.append(("collection_windows", "; ".join(w.text() for w in before.windows), "; ".join(w.text() for w in after.windows)))
    # handling answers are reported as one field in the history
    handling = [(n, o, v) for n, o, v in out if n.startswith("handling_")]
    if handling:
        out = [c for c in out if not c[0].startswith("handling_")]
        out.append(("handling", _handling_text(before), _handling_text(after)))
    return out


def _handling_text(d: OfferData) -> str:
    def yn(v: bool | None) -> str:
        return "-" if v is None else ("yes" if v else "no")

    return (f"refrigerated={yn(d.handling_refrigerated)}, sealed_packaging={yn(d.handling_sealed_packaging)}, "
            f"fits_passenger_car={yn(d.handling_fits_passenger_car)}")


def update(session: Session, principal: Principal, offer_id: uuid.UUID, expected_version: int, patch: dict[str, Any]) -> dict[str, Any]:
    """FR-DCM-04 (AC-DCM-22/27/40). One transaction: the edit, version + 1, the edit record, P2 and the
    outbox rows; TR3 after commit. A no-op writes nothing."""
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)  # GR-06: account first; GR-03 re-read
        offer = T.lock_offer(uow.session, offer_id)
        if offer.owner_id != principal.id or offer.status == OfferStatus.DRAFT:
            raise AppError(ErrorCode.NOT_FOUND)
        status = rules.effective_status(offer)
        if status != OfferStatus.AVAILABLE:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)  # EXPIRED included (AC-DCM-40)
        if offer.version != expected_version:
            raise AppError("OFFER_CHANGED", current_version=offer.version)
        stored_windows = views.windows_of(uow.session, offer.id)
        before = rules.data_of(offer, stored_windows)
        merged = OfferData(**{**before.__dict__, **patch})
        after = rules.validate_offer_for_publish(merged, existing_windows=before.windows, stored_start=before.availability_start)
        changes = _changes(before, after)
        if not changes:  # GR-08: a no-op changes nothing
            return {"offer": views.offer_out(uow.session, offer, owner_view=True), "cancelled_proposals_count": 0}
        T._set_fields(offer, after)
        offer.version += 1
        offer.updated_at = utcnow()
        T.replace_windows(uow.session, offer, after.windows)
        edit = OfferEdit(offer_id=offer.id, kind=EditKind.EDIT.value, actor_type=ActorType.ORGANIZATION.value, actor_id=principal.id)
        uow.session.add(edit)
        uow.session.flush()
        for name, old, new in changes:
            uow.session.add(OfferEditChange(edit_id=edit.id, field_name=name, old_value=old, new_value=new))
        recipients = stubs.cancel_open_proposals_for_offer(uow.session, offer.id, "OFFER_EDITED")  # P2, same transaction
        _send(uow.session, recipients)
        stubs.request_matching_for_offer(uow.session, offer.id)  # TR3
        uow.session.flush()
        return {"offer": views.offer_out(uow.session, offer, owner_view=True), "cancelled_proposals_count": len(recipients)}


# ============================================================================== 5. cancel


def cancel(session: Session, principal: Principal, offer_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    """FR-DCM-04 T6/T9: AVAILABLE + P2, or MATCHED + P4 (the charity gets MATCHED_OFFER_CANCELLED)."""
    text = (reason or "").strip() or None
    if text is not None and len(text) > 500:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "LENGTH_INVALID")])
    session.rollback()
    with unit_of_work(session) as uow:
        lock_account_for_update(uow.session, principal.id)
        offer = T.lock_offer(uow.session, offer_id)
        if offer.owner_id != principal.id or offer.status == OfferStatus.DRAFT:
            raise AppError(ErrorCode.NOT_FOUND)
        left = T.cancel_by_donor(uow.session, offer, principal.id, text)
        cancelled_proposals, match_cancelled = 0, False
        if left == OfferStatus.AVAILABLE:
            recipients = stubs.cancel_open_proposals_for_offer(uow.session, offer.id, "OFFER_CANCELLED")  # P2
            cancelled_proposals = len(recipients)
        else:
            recipients = stubs.cancel_confirmed_match_for_offer(uow.session, offer.id, principal.id, text)  # P4
            match_cancelled = True
        _send(uow.session, recipients)
        uow.session.flush()
        return {"offer": views.offer_out(uow.session, offer, owner_view=True),
                "cancelled_proposals_count": cancelled_proposals, "match_cancelled": match_cancelled}


# ============================================================================== 6–8. photos


def _photo_edit(session: Session, offer: Offer, kind: EditKind, actor_id: uuid.UUID, old: str | None, new: str | None) -> None:
    edit = OfferEdit(offer_id=offer.id, kind=kind.value, actor_type=ActorType.ORGANIZATION.value, actor_id=actor_id)
    session.add(edit)
    session.flush()
    session.add(OfferEditChange(edit_id=edit.id, field_name="photo", old_value=old, new_value=new))


def _owned_available(session: Session, principal: Principal, offer_id: uuid.UUID) -> Offer:
    lock_account_for_update(session, principal.id)
    offer = T.lock_offer(session, offer_id)
    if offer.owner_id != principal.id or offer.status == OfferStatus.DRAFT:
        raise AppError(ErrorCode.NOT_FOUND)
    status = rules.effective_status(offer)
    if status != OfferStatus.AVAILABLE:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
    return offer


def check_photo_target(session: Session, principal: Principal, offer_id: uuid.UUID) -> None:
    """Before receiving the upload: ownership and state (the upload itself is checked by GR-12)."""
    offer = session.get(Offer, offer_id)
    if offer is None or offer.owner_id != principal.id or offer.status == OfferStatus.DRAFT:
        raise AppError(ErrorCode.NOT_FOUND)
    status = rules.effective_status(offer)
    if status != OfferStatus.AVAILABLE:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=status)


def add_photo(session: Session, principal: Principal, offer_id: uuid.UUID, received: ReceivedFile) -> dict[str, Any]:
    """FR-DCM-07: at most 5 active photos; logged as PHOTO_ADDED; version and proposals untouched."""
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            offer = _owned_available(uow.session, principal, offer_id)
            active = uow.session.execute(
                select(func.count()).select_from(OfferPhoto).where(OfferPhoto.offer_id == offer.id, OfferPhoto.removed_at.is_(None))
            ).scalar_one()
            if active >= MAX_PHOTOS:
                raise AppError("PHOTO_LIMIT_REACHED")
            stored = store_file(uow, received, purpose="OFFER_PHOTO", owner_account_id=principal.id)
            uow.session.flush()
            photo = OfferPhoto(offer_id=offer.id, file_id=stored.id)
            uow.session.add(photo)
            uow.session.flush()
            _photo_edit(uow.session, offer, EditKind.PHOTO_ADDED, principal.id, None, str(photo.id))
            return {"id": photo.id, "url": views.photo_url(offer.id, photo.id)}
    finally:
        received.discard()


def remove_photo(session: Session, principal: Principal, offer_id: uuid.UUID, photo_id: uuid.UUID) -> None:
    session.rollback()
    with unit_of_work(session) as uow:
        offer = T.lock_offer(uow.session, offer_id)
        if offer.owner_id != principal.id or offer.status == OfferStatus.DRAFT:
            raise AppError(ErrorCode.NOT_FOUND)
        photo = lock_in_order(uow.session, [(OfferPhoto, photo_id)])[(OfferPhoto, photo_id)]
        if photo is None or photo.offer_id != offer.id or photo.removed_at is not None:
            raise AppError(ErrorCode.NOT_FOUND)
        status = rules.effective_status(offer)
        if status != OfferStatus.AVAILABLE:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
        photo.removed_at = utcnow()
        _photo_edit(uow.session, offer, EditKind.PHOTO_REMOVED, principal.id, str(photo.id), None)


def photo_file(session: Session, principal: Principal, offer_id: uuid.UUID, photo_id: uuid.UUID) -> StoredFile:
    """PFR-DCM-02: owner, administrators, or a Receiver allowed to see the offer's public fields."""
    offer = session.get(Offer, offer_id)
    photo = session.get(OfferPhoto, photo_id)
    if offer is None or photo is None or photo.offer_id != offer.id or photo.removed_at is not None:
        raise AppError(ErrorCode.NOT_FOUND)
    viewer = session.get(Account, principal.id)
    if viewer is None or rules.offer_visibility(session, viewer, offer) == rules.Visibility.NONE:
        raise AppError(ErrorCode.NOT_FOUND)
    stored = session.get(StoredFile, photo.file_id)
    if stored is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return stored
