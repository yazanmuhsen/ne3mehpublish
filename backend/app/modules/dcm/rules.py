"""Module 2.2 rules (docs/contracts/dcm.md): creation/edit validation (FR-DCM-02/03, Part I §5,
Q-19 field codes), effective status (GR-09), matchability (FR-DCM-06) and visibility (PFR-DCM-02).

All calendar checks use Asia/Amman and the core clock (GR-05) and run inside the writing
transaction. Other modules use these functions; they never copy the rules.
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field, replace
from datetime import date, datetime, time
from decimal import Decimal
from enum import StrEnum
from typing import Any

from sqlalchemy import and_, select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus, OrgType, Role
from app.core.clock import amman_now
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError
from app.modules.dcm import stubs
from app.modules.dcm.models import FOOD_CATEGORIES, WHOLE_UNITS, Category, Offer, OfferStatus, OfferWindow, Unit

START_IN_PAST = "START_IN_PAST"  # openapi FieldError example; Q-19


@dataclass(frozen=True)
class WindowData:
    date: date
    start: time
    end: time

    def same_as(self, other: WindowData) -> bool:
        return (self.date, self.start, self.end) == (other.date, other.start, other.end)

    def text(self) -> str:
        return f"{self.date.isoformat()} {self.start:%H:%M}–{self.end:%H:%M}"


@dataclass(frozen=True)
class OfferData:
    """The publishable fields of an offer, already parsed (pydantic did the formats)."""

    item_name: str | None = None
    category: str | None = None
    quantity: Decimal | None = None
    unit: str | None = None
    expiry_date: date | None = None
    availability_start: date | None = None
    availability_end: date | None = None
    notes: str | None = None
    pickup_address_text: str | None = None
    pickup_latitude: float | None = None
    pickup_longitude: float | None = None
    handling_refrigerated: bool | None = None
    handling_sealed_packaging: bool | None = None
    handling_fits_passenger_car: bool | None = None
    windows: tuple[WindowData, ...] = field(default_factory=tuple)

    @property
    def is_food(self) -> bool:
        return self.category in FOOD_CATEGORIES

    def normalized(self) -> OfferData:
        """GR-14: free text trimmed; blank notes → null; expiry only for food (stored null otherwise)."""
        notes = (self.notes or "").strip() or None
        return replace(
            self,
            item_name=(self.item_name or "").strip() or None,
            notes=notes,
            pickup_address_text=(self.pickup_address_text or "").strip() or None,
            expiry_date=self.expiry_date if self.is_food else None,
        )


def data_of(offer: Offer, windows: list[OfferWindow]) -> OfferData:
    return OfferData(
        item_name=offer.item_name, category=offer.category, quantity=offer.quantity, unit=offer.unit,
        expiry_date=offer.expiry_date, availability_start=offer.availability_start, availability_end=offer.availability_end,
        notes=offer.notes, pickup_address_text=offer.pickup_address_text, pickup_latitude=offer.pickup_latitude,
        pickup_longitude=offer.pickup_longitude, handling_refrigerated=offer.handling_refrigerated,
        handling_sealed_packaging=offer.handling_sealed_packaging, handling_fits_passenger_car=offer.handling_fits_passenger_car,
        windows=tuple(sorted((WindowData(w.date, w.start_time, w.end_time) for w in windows), key=lambda w: (w.date, w.start))),
    )


# ---- validation (FR-DCM-02/03, Part I §5) -----------------------------------------------------------------


def _decimals(q: Decimal) -> int:
    exponent = q.normalize().as_tuple().exponent
    return max(0, -exponent) if isinstance(exponent, int) else 0


def check_offer(
    data: OfferData,
    *,
    now: datetime | None = None,
    existing_windows: tuple[WindowData, ...] = (),
    stored_start: date | None = None,
) -> list[FieldError]:
    """Every creation rule; returns all field errors (empty = publishable).

    [existing_windows] are the stored windows on edit (an unchanged window that has ended is kept);
    [stored_start] is the stored availability start (checked against today only when changed).
    """
    local = now or amman_now()
    today, minute = local.date(), local.time().replace(second=0, microsecond=0)
    d = data.normalized()
    errors: list[FieldError] = []

    def add(path: str, code: str) -> None:
        errors.append(FieldError(path, code))

    if d.item_name is None:
        add("item_name", FieldCode.FIELD_REQUIRED)
    elif not 2 <= len(d.item_name) <= 100:
        add("item_name", FieldCode.LENGTH_INVALID)
    if d.category is None:
        add("category", FieldCode.FIELD_REQUIRED)
    if d.unit is None:
        add("unit", FieldCode.FIELD_REQUIRED)
    if d.quantity is None:
        add("quantity", FieldCode.FIELD_REQUIRED)
    elif _decimals(d.quantity) > 2 or (d.unit in WHOLE_UNITS and _decimals(d.quantity) > 0):
        add("quantity", FieldCode.INVALID_FORMAT)
    elif not Decimal(0) < d.quantity <= Decimal(100000):
        add("quantity", FieldCode.VALUE_OUT_OF_RANGE)

    if d.is_food:
        if d.expiry_date is None:
            add("expiry_date", FieldCode.FIELD_REQUIRED)
        elif d.expiry_date < today:
            add("expiry_date", START_IN_PAST)

    start, end = d.availability_start, d.availability_end
    if start is None:
        add("availability_start", FieldCode.FIELD_REQUIRED)
    elif start != stored_start and start < today:
        add("availability_start", START_IN_PAST)
    if end is None:
        add("availability_end", FieldCode.FIELD_REQUIRED)
    elif start is not None and end < start:
        add("availability_end", FieldCode.VALUE_OUT_OF_RANGE)  # end on or after start: same-day offers allowed (02.5, Q-20)
    elif end < today:
        add("availability_end", START_IN_PAST)
    elif d.is_food and d.expiry_date is not None and end > d.expiry_date:
        add("availability_end", FieldCode.VALUE_OUT_OF_RANGE)  # food: end on or before expiry (02.9)

    if d.notes is not None and len(d.notes) > 500:
        add("notes", FieldCode.LENGTH_INVALID)
    if d.pickup_address_text is None:
        add("pickup_address_text", FieldCode.FIELD_REQUIRED)
    elif len(d.pickup_address_text) > 200:
        add("pickup_address_text", FieldCode.LENGTH_INVALID)
    for name in ("pickup_latitude", "pickup_longitude"):
        if getattr(d, name) is None:
            add(name, FieldCode.FIELD_REQUIRED)

    windows = d.windows
    if not windows:
        add("collection_windows", FieldCode.FIELD_REQUIRED)
    elif len(windows) > 10:
        add("collection_windows", FieldCode.VALUE_OUT_OF_RANGE)
    for i, w in enumerate(windows[:10]):
        path = f"collection_windows[{i}]"
        if start is not None and end is not None and not start <= w.date <= end:
            add(f"{path}.date", FieldCode.VALUE_OUT_OF_RANGE)
        if not w.end > w.start:
            add(f"{path}.end_time", FieldCode.VALUE_OUT_OF_RANGE)
            continue
        unchanged = any(w.same_as(x) for x in existing_windows)
        ended = w.date < today or (w.date == today and w.end <= minute)
        if not unchanged and ended:
            add(path, START_IN_PAST)  # a new or changed window must not have ended
            continue
        if any(o.date == w.date and w.start < o.end and o.start < w.end for o in windows[:i]):
            add(path, FieldCode.VALUE_OUT_OF_RANGE)  # overlaps an earlier window (touching allowed)
    return errors


def validate_offer_for_publish(
    data: OfferData, *, now: datetime | None = None, existing_windows: tuple[WindowData, ...] = (), stored_start: date | None = None
) -> OfferData:
    """FR-DCM-05: a Draft becomes Available only with every creation rule passing (2.3 confirmDraft).
    Returns the normalized data or raises 400 VALIDATION_ERROR with all field errors."""
    errors = check_offer(data, now=now, existing_windows=existing_windows, stored_start=stored_start)
    if errors:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=errors)
    return data.normalized()


# ---- effective status and matchability (GR-09, FR-DCM-06) ---------------------------------------------------


def effective_status(offer: Offer, today: date | None = None) -> str:
    """A stored AVAILABLE offer whose end date has passed (Amman) is EXPIRED, everywhere."""
    day = today or amman_now().date()
    if offer.status == OfferStatus.AVAILABLE and offer.availability_end is not None and offer.availability_end < day:
        return OfferStatus.EXPIRED.value
    return offer.status


def effective_status_matches(status: OfferStatus, today: date) -> Any:
    """SQL condition: the offer's effective status equals [status] (list filters, PFR-DCM-01)."""
    if status == OfferStatus.EXPIRED:
        return (Offer.status == OfferStatus.EXPIRED) | and_(Offer.status == OfferStatus.AVAILABLE, Offer.availability_end < today)
    if status == OfferStatus.AVAILABLE:
        return and_(Offer.status == OfferStatus.AVAILABLE, Offer.availability_end >= today)
    return Offer.status == status.value


def is_matchable(offer: Offer, owner: Account, today: date | None = None) -> bool:
    """FR-DCM-06 / AC-DCM-40: effectively AVAILABLE and the owner Approved (a restricted owner's
    offers are hidden without a status change; the owner's status is read now, GR-03)."""
    return effective_status(offer, today) == OfferStatus.AVAILABLE and owner.status == AccountStatus.APPROVED


def active_offer_clause(today: date) -> Any:
    """The same rule as a SQL condition for matching and browse queries (2.5)."""
    approved_owner = select(Account.id).where(Account.id == Offer.owner_id, Account.status == AccountStatus.APPROVED.value).exists()
    return and_(Offer.status == OfferStatus.AVAILABLE, Offer.availability_end >= today, approved_owner)


# ---- visibility (PFR-DCM-01/02) ----------------------------------------------------------------------------


class Visibility(StrEnum):
    PICKUP = "PICKUP"  # every field including the pickup text and pin
    PUBLIC = "PUBLIC"  # public fields only (OfferPublic)
    NONE = "NONE"  # NOT_FOUND


def offer_visibility(session: Session, viewer: Account, offer: Offer, today: date | None = None) -> Visibility:
    """Owner and administrators (non-Draft) see everything; the matched charity sees the pickup while
    the match is CONFIRMED or COMPLETED; an Approved Receiver sees the public fields of an effectively
    AVAILABLE offer of an Approved donor, or of an offer it has or had a proposal or match on."""
    if offer.status == OfferStatus.DRAFT:
        return Visibility.PICKUP if viewer.id == offer.owner_id else Visibility.NONE
    if viewer.role == Role.ADMIN.value or viewer.id == offer.owner_id:
        return Visibility.PICKUP
    if viewer.org_type != OrgType.RECEIVER.value or viewer.status != AccountStatus.APPROVED.value:
        return Visibility.NONE
    match = stubs.confirmed_match_for_offer(session, offer.id)
    if match is not None and match.receiver_id == viewer.id and match.status in ("CONFIRMED", "COMPLETED"):
        return Visibility.PICKUP
    if stubs.is_involved(session, viewer.id, offer.id):
        return Visibility.PUBLIC
    owner = session.get(Account, offer.owner_id)
    if owner is not None and is_matchable(offer, owner, today):
        return Visibility.PUBLIC
    return Visibility.NONE


def new_client_request_id() -> uuid.UUID:
    return uuid.uuid4()


def all_categories() -> list[str]:
    return [c.value for c in Category]


def all_units() -> list[str]:
    return [u.value for u in Unit]
