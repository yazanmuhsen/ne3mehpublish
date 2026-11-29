"""Module 2.4 rules (docs/contracts/cnm.md): creation/edit validation (FR-CNM-02/03/06, Part I §5,
C3 field codes), effective status (GR-09, PFR-CNM-03), matchability and visibility (PFR-CNM-02).

All calendar checks use Asia/Amman and the core clock (GR-05). Other modules use these functions;
they never copy the rules.
"""

from __future__ import annotations

from dataclasses import dataclass, field, replace
from datetime import date, datetime
from decimal import Decimal
from enum import StrEnum
from typing import Any

from sqlalchemy import and_, select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus, OrgType, Role
from app.core.clock import amman_now
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError
from app.modules.cnm import stubs
from app.modules.cnm.models import EntryState, Request, RequestMatchEntry, RequestStatus, RequestWindow, Urgency
from app.modules.dcm.models import WHOLE_UNITS
from app.modules.dcm.rules import START_IN_PAST, WindowData, _decimals

FIELD_LOCKED = "FIELD_LOCKED"  # C2
QUANTITY_BELOW_MATCHED = "QUANTITY_BELOW_MATCHED"  # C2


@dataclass(frozen=True)
class RequestData:
    """The fields of a request, already parsed (pydantic did the formats)."""

    item_name: str | None = None
    category: str | None = None
    quantity: Decimal | None = None
    unit: str | None = None
    urgency: str = Urgency.LOW.value
    needed_by: date | None = None
    open_until: date | None = None
    notes: str | None = None
    address_text: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    req_refrigerated: bool = False
    req_sealed_packaging: bool = False
    req_fits_passenger_car: bool = False
    windows: tuple[WindowData, ...] = field(default_factory=tuple)

    def normalized(self) -> RequestData:
        """GR-14: free text trimmed; blank item name / notes → null."""
        return replace(
            self,
            item_name=(self.item_name or "").strip() or None,
            notes=(self.notes or "").strip() or None,
            address_text=(self.address_text or "").strip() or None,
        )


def data_of(r: Request, windows: list[RequestWindow]) -> RequestData:
    return RequestData(
        item_name=r.item_name, category=r.category, quantity=r.quantity, unit=r.unit, urgency=r.urgency,
        needed_by=r.needed_by, open_until=r.open_until, notes=r.notes, address_text=r.address_text,
        latitude=r.latitude, longitude=r.longitude, req_refrigerated=r.req_refrigerated,
        req_sealed_packaging=r.req_sealed_packaging, req_fits_passenger_car=r.req_fits_passenger_car,
        windows=tuple(sorted((WindowData(w.date, w.start_time, w.end_time) for w in windows), key=lambda w: (w.date, w.start))),
    )


# ---- validation (FR-CNM-02/03/06, Part I §5) ---------------------------------------------------------------


def check_request(
    data: RequestData,
    *,
    now: datetime | None = None,
    stored: RequestData | None = None,
    matched: Decimal = Decimal(0),
    has_confirmed_match: bool = False,
) -> list[FieldError]:
    """Every creation/edit rule; returns all field errors (empty = valid).

    On edit, [stored] holds the stored values: dates are checked against today only when changed,
    an unchanged ended window is kept, and with a confirmed match item/category/unit are locked and
    the quantity may not go below [matched] (FR-CNM-04).
    """
    local = now or amman_now()
    today, minute = local.date(), local.time().replace(second=0, microsecond=0)
    d = data.normalized()
    errors: list[FieldError] = []

    def add(path: str, code: str) -> None:
        errors.append(FieldError(path, code))

    if d.item_name is not None and not 2 <= len(d.item_name) <= 100:
        add("item_name", FieldCode.LENGTH_INVALID)
    if d.category is None:
        add("category", FieldCode.FIELD_REQUIRED)
    if d.unit is None:
        add("unit", FieldCode.FIELD_REQUIRED)
    if stored is not None and has_confirmed_match:
        for name in ("item_name", "category", "unit"):
            if getattr(d, name) != getattr(stored, name):
                add(name, FIELD_LOCKED)
    if d.quantity is None:
        add("quantity", FieldCode.FIELD_REQUIRED)
    elif _decimals(d.quantity) > 2 or (d.unit in WHOLE_UNITS and _decimals(d.quantity) > 0):
        add("quantity", FieldCode.INVALID_FORMAT)
    elif not Decimal(0) < d.quantity <= Decimal(100000):
        add("quantity", FieldCode.VALUE_OUT_OF_RANGE)
    elif d.quantity < matched:
        add("quantity", QUANTITY_BELOW_MATCHED)

    stored_needed = stored.needed_by if stored else None
    stored_open = stored.open_until if stored else None
    needed, open_until = d.needed_by, d.open_until
    if needed is None:
        if d.urgency == Urgency.HIGH:
            add("needed_by", FieldCode.FIELD_REQUIRED)
    elif needed != stored_needed and needed < today:
        add("needed_by", START_IN_PAST)
    if open_until is None:
        add("open_until", FieldCode.FIELD_REQUIRED)
    elif open_until != stored_open and open_until < today:
        add("open_until", START_IN_PAST)
    elif needed is not None and open_until > needed:
        add("open_until", FieldCode.VALUE_OUT_OF_RANGE)

    if d.notes is not None and len(d.notes) > 500:
        add("notes", FieldCode.LENGTH_INVALID)
    if d.address_text is None:
        add("address_text", FieldCode.FIELD_REQUIRED)
    elif len(d.address_text) > 200:
        add("address_text", FieldCode.LENGTH_INVALID)
    for name in ("latitude", "longitude"):
        if getattr(d, name) is None:
            add(name, FieldCode.FIELD_REQUIRED)

    windows = d.windows
    existing = stored.windows if stored else ()
    if not windows:
        add("collection_windows", FieldCode.FIELD_REQUIRED)
    elif len(windows) > 10:
        add("collection_windows", FieldCode.VALUE_OUT_OF_RANGE)
    for i, w in enumerate(windows[:10]):
        path = f"collection_windows[{i}]"
        if needed is not None and w.date > needed:
            add(f"{path}.date", FieldCode.VALUE_OUT_OF_RANGE)  # none after the needed-by date (C6)
        if not w.end > w.start:
            add(f"{path}.end_time", FieldCode.VALUE_OUT_OF_RANGE)
            continue
        unchanged = any(w.same_as(x) for x in existing)
        ended = w.date < today or (w.date == today and w.end <= minute)
        if not unchanged and ended:
            add(path, START_IN_PAST)
            continue
        if any(o.date == w.date and w.start < o.end and o.start < w.end for o in windows[:i]):
            add(path, FieldCode.VALUE_OUT_OF_RANGE)
    return errors


def validate_request(data: RequestData, **kw: Any) -> RequestData:
    """Returns the normalized data or raises 400 VALIDATION_ERROR with all field errors."""
    errors = check_request(data, **kw)
    if errors:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=errors)
    return data.normalized()


# ---- quantities, effective status, matchability (FR-CNM-05, GR-09, PFR-CNM-03) ------------------------------


def remaining(r: Request) -> Decimal:
    return r.quantity - r.matched_quantity


def effective_status(r: Request, today: date | None = None) -> str:
    """A stored OPEN request whose open-until date has passed (Amman) is EXPIRED, everywhere.
    MATCHED requests never expire (confirmed matches are unaffected)."""
    day = today or amman_now().date()
    if r.status == RequestStatus.OPEN and r.open_until < day:
        return RequestStatus.EXPIRED.value
    return r.status


def effective_status_matches(status: RequestStatus, today: date) -> Any:
    """SQL condition: the request's effective status equals [status] (list filters, PFR-CNM-01)."""
    if status == RequestStatus.EXPIRED:
        return (Request.status == RequestStatus.EXPIRED) | and_(Request.status == RequestStatus.OPEN, Request.open_until < today)
    if status == RequestStatus.OPEN:
        return and_(Request.status == RequestStatus.OPEN, Request.open_until >= today)
    return Request.status == status.value


def is_matchable(r: Request, owner: Account, today: date | None = None) -> bool:
    """PFR-CNM-03: effectively OPEN, something remaining, and the owner Approved (GR-03: read now)."""
    return (effective_status(r, today) == RequestStatus.OPEN and remaining(r) > 0
            and owner.status == AccountStatus.APPROVED)


def active_request_clause(today: date) -> Any:
    """The same rule as a SQL condition for matching queries (2.5)."""
    approved_owner = select(Account.id).where(Account.id == Request.owner_id, Account.status == AccountStatus.APPROVED.value).exists()
    return and_(Request.status == RequestStatus.OPEN, Request.open_until >= today,
                Request.matched_quantity < Request.quantity, approved_owner)


def has_confirmed_match(session: Session, request_id: Any) -> bool:
    """Any CONFIRMED or COMPLETED ledger entry (FR-CNM-04 locks)."""
    return session.execute(
        select(RequestMatchEntry.id).where(
            RequestMatchEntry.request_id == request_id,
            RequestMatchEntry.state.in_([EntryState.CONFIRMED.value, EntryState.COMPLETED.value]),
        ).limit(1)
    ).first() is not None


# ---- visibility (PFR-CNM-02) -------------------------------------------------------------------------------


class Visibility(StrEnum):
    ADDRESS = "ADDRESS"  # every field including the address and pin
    PUBLIC = "PUBLIC"  # public fields only (RequestPublic)
    NONE = "NONE"  # NOT_FOUND


def request_visibility(session: Session, viewer: Account, r: Request) -> Visibility:
    """Owner and administrators see everything; a Donator whose offer is in a CONFIRMED or COMPLETED
    ledger entry sees the address; a Donator with (or who had) a proposal or match sees the public
    fields; nobody else sees the request. Requests carry no contact details."""
    from app.modules.dcm.models import Offer  # local: the ledger names offers, not the other way round

    if viewer.role == Role.ADMIN.value or viewer.id == r.owner_id:
        return Visibility.ADDRESS
    if viewer.org_type != OrgType.DONATOR.value or viewer.status != AccountStatus.APPROVED.value:
        return Visibility.NONE
    donor_entry = session.execute(
        select(RequestMatchEntry.id).join(Offer, Offer.id == RequestMatchEntry.offer_id).where(
            RequestMatchEntry.request_id == r.id, Offer.owner_id == viewer.id,
            RequestMatchEntry.state.in_([EntryState.CONFIRMED.value, EntryState.COMPLETED.value]),
        ).limit(1)
    ).first()
    if donor_entry is not None:
        return Visibility.ADDRESS
    if stubs.is_involved_in_request(session, viewer.id, r.id):
        return Visibility.PUBLIC
    return Visibility.NONE


def request_public_out(session: Session, r: Request, today: date | None = None) -> dict[str, Any]:
    """RequestPublic (PFR-CNM-02): no address, no pin, no contacts. Used by 2.5."""
    from app.modules.cnm import views

    return views.request_public_out(session, r, today)
