"""Module 2.6 endpoint logic (docs/contracts/dcc.md). GR-02 steps 1–4 run in the router's `access(...)`;
ownership (NOT_FOUND, or FORBIDDEN for an administrator's conversation per GR-16) and state here.

Lock order (GR-06): account → offer → match → arrangement / contact / report rows.
"""

from __future__ import annotations

import re
import uuid
from dataclasses import dataclass
from datetime import date, time, timedelta
from typing import Any

from sqlalchemy import exists, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_admin_action, write_status_log
from app.core.auth.models import Account
from app.core.clock import amman_to_utc, utcnow
from app.core.db import unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules import na
from app.modules.aidm import scoring
from app.modules.aidm.models import DonationMatch, MatchStatus, MatchStatusLog
from app.modules.cnm.models import Request
from app.modules.cnm.views import request_public_out
from app.modules.dcc import stubs
from app.modules.dcc.models import (
    Arrangement,
    ArrangementLog,
    ArrangementStatus,
    HandoffContact,
    Message,
    Report,
    ReportStatus,
    ReportStatusLog,
    Side,
    TransportMethod,
)
from app.modules.dcm import rules as dcm_rules
from app.modules.dcm import transitions as T
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.dcm.views import offer_public_out, qty

register_error_codes(
    {"ARRANGEMENT_CHANGED": 409, "HANDOFF_CONTACT_REQUIRED": 409, "ALREADY_EXISTS": 409},
    {"ARRANGEMENT_CHANGED": "The arrangement was changed.", "HANDOFF_CONTACT_REQUIRED": "Add your handoff contact first.",
     "ALREADY_EXISTS": "It already exists."},
)

ACTIVE_OFFER = (OfferStatus.MATCHED.value, OfferStatus.COLLECTED.value, OfferStatus.UNDER_REVIEW.value)
CONTACT_EDITABLE = (OfferStatus.MATCHED.value, OfferStatus.COLLECTED.value)  # frozen while Under Review (2.7 C9)
FOOD = ("COOKED_FOOD", "PACKAGED_FOOD", "FRESH_PRODUCE")
PHONE = re.compile(r"^\+?[0-9]{8,15}$")
ADMIN_NAME = "Administrator"


def _page(total: int, items: list[dict[str, Any]], page: int) -> dict[str, Any]:
    return {"items": items, "page": page, "page_size": PAGE_SIZE, "total": total}


# ============================================================================ access (D-19, GR-16)


def _donation(session: Session, principal: Principal, match_id: uuid.UUID) -> DonationMatch:
    """A confirmed match the caller may see: a party, or any administrator. Else NOT_FOUND (AC-DCC-01)."""
    m = session.get(DonationMatch, match_id)
    if m is None or m.confirmed_at is None:
        raise AppError(ErrorCode.NOT_FOUND)
    if not principal.is_admin and principal.id not in (m.donor_id, m.receiver_id):
        raise AppError(ErrorCode.NOT_FOUND)
    return m


def unresolved_report_exists(session: Session, match_id: uuid.UUID, reporter_id: uuid.UUID | None = None) -> bool:
    q = exists().where(Report.type == "DONATION", Report.match_id == match_id, Report.status != ReportStatus.RESOLVED.value)
    if reporter_id is not None:
        q = q.where(Report.reporter_id == reporter_id)
    return session.execute(select(q)).scalar_one()


def admin_may_read(session: Session, m: DonationMatch) -> bool:
    """GR-16 / D-20: administrators read the conversation only with an unresolved report or Under Review."""
    offer = session.get(Offer, m.offer_id)
    return offer.status == OfferStatus.UNDER_REVIEW or unresolved_report_exists(session, m.id)


def _conversation_access(session: Session, principal: Principal, m: DonationMatch) -> None:
    if principal.is_admin and not admin_may_read(session, m):
        raise AppError(ErrorCode.FORBIDDEN)


def _side(m: DonationMatch, account_id: uuid.UUID) -> str:
    return Side.DONOR.value if m.donor_id == account_id else Side.RECEIVER.value


def _other(m: DonationMatch, side: str) -> uuid.UUID:
    return m.receiver_id if side == Side.DONOR else m.donor_id


# ============================================================================ contacts at confirmation (C1)


def create_contacts(session: Session, match_id: uuid.UUID) -> None:
    """Called in the confirmation transaction (2.5): both contacts prefilled from the profiles."""
    m = session.get(DonationMatch, match_id)
    for side, account_id in ((Side.DONOR, m.donor_id), (Side.RECEIVER, m.receiver_id)):
        a = session.get(Account, account_id)
        phone = re.sub(r"[\s-]", "", a.phone or "")
        name = (a.contact_person_name or "").strip()
        if not (2 <= len(name) <= 100 and PHONE.match(phone)):
            continue  # the party enters it on the donation page
        session.execute(insert(HandoffContact).values(match_id=m.id, side=side.value, name=name, phone=phone, updated_at=utcnow())
                        .on_conflict_do_nothing())


# ============================================================================ views


def _view(m: DonationMatch) -> str:
    if m.status == MatchStatus.COMPLETED:
        return "COMPLETED"
    if m.status == MatchStatus.CANCELLED:
        return "CANCELLED"
    return "ACTIVE"


def _values(method: str | None, d: date | None, t: time | None, loc: str | None, notes: str | None) -> dict[str, Any] | None:
    if method is None:
        return None
    return {"transport_method": method, "date": d.isoformat(), "start_time": t.strftime("%H:%M"), "location_text": loc, "notes": notes}


def proposal_of(a: Arrangement) -> dict[str, Any]:
    return _values(a.p_method, a.p_date, a.p_time, a.p_location, a.p_notes)  # type: ignore[return-value]


def agreed_of(a: Arrangement) -> dict[str, Any] | None:
    return _values(a.agreed_method, a.agreed_date, a.agreed_time, a.agreed_location, a.agreed_notes)


def arrangement_out(a: Arrangement | None, side: str | None, offer_status: str) -> dict[str, Any] | None:
    if a is None:
        return None
    can = side is not None and a.status == ArrangementStatus.PROPOSED and a.proposed_by_side != side and offer_status == OfferStatus.MATCHED
    return {"status": a.status, "version": a.version, "proposed_by_side": a.proposed_by_side,
            "proposal": proposal_of(a) if a.status == ArrangementStatus.PROPOSED else None,
            "agreed": agreed_of(a), "agreed_at": a.agreed_at, "can_accept": can, "can_reject": can}


def _contacts(session: Session, match_id: uuid.UUID) -> list[HandoffContact]:
    return list(session.execute(select(HandoffContact).where(HandoffContact.match_id == match_id).order_by(HandoffContact.side)).scalars())


def contact_out(c: HandoffContact) -> dict[str, Any]:
    return {"side": c.side, "name": c.name, "phone": c.phone, "updated_at": c.updated_at}


def _location(text_: str | None, lat: float | None, lon: float | None) -> dict[str, Any]:
    return {"address_text": text_, "latitude": lat, "longitude": lon}


def _timeline(session: Session, m: DonationMatch) -> list[dict[str, Any]]:
    logs = session.execute(select(MatchStatusLog).where(MatchStatusLog.match_id == m.id)
                           .order_by(MatchStatusLog.created_at, MatchStatusLog.id)).scalars().all()  # every match event (2.9 C5)
    arr = session.execute(select(ArrangementLog).where(ArrangementLog.match_id == m.id)).scalars().all()
    ids = {x.actor_id for x in [*logs, *arr] if x.actor_id is not None}
    names = dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(ids))).all()) if ids else {}
    out = [{"at": x.created_at, "source": "MATCH", "event": x.event,
            "actor_name": "System" if x.actor_id is None else names.get(x.actor_id, ""), "detail": x.reason} for x in logs]
    out += [{"at": x.created_at, "source": "ARRANGEMENT", "event": x.event, "actor_name": names.get(x.actor_id, ""), "detail": x.reason}
            for x in arr]
    from app.modules.dcm.models import OfferStatusLog

    offer_logs = session.execute(select(OfferStatusLog).where(OfferStatusLog.offer_id == m.offer_id,
                                                              OfferStatusLog.created_at >= m.confirmed_at)).scalars().all()
    more = {x.actor_id for x in offer_logs if x.actor_id is not None} - set(names)
    if more:
        names.update(dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(more))).all()))
    out += [{"at": x.created_at, "source": "OFFER", "event": x.event,
             "actor_name": "System" if x.actor_id is None else ("Administrator" if x.actor_type == "ADMIN" else names.get(x.actor_id, "")),
             "detail": x.reason} for x in offer_logs if x.to_status != "MATCHED"]
    return sorted(out, key=lambda e: e["at"], reverse=True)


def donation_out(session: Session, m: DonationMatch, principal: Principal) -> dict[str, Any]:
    o, r = session.get(Offer, m.offer_id), session.get(Request, m.request_id)
    donor, receiver = session.get(Account, m.donor_id), session.get(Account, m.receiver_id)
    side = None if principal.is_admin else _side(m, principal.id)
    offer_status = dcm_rules.effective_status(o)
    reveal = principal.is_admin or m.status in (MatchStatus.CONFIRMED.value, MatchStatus.COMPLETED.value)  # C12
    arrangement = session.get(Arrangement, m.id)
    active = offer_status in ACTIVE_OFFER and m.status == MatchStatus.CONFIRMED
    can_read = side is not None or admin_may_read(session, m)
    my_report = None
    if side is not None:
        my_report = session.execute(select(Report).where(Report.type == "DONATION", Report.match_id == m.id, Report.reporter_id == principal.id,
                                                         Report.status != ReportStatus.RESOLVED.value)).scalar_one_or_none()
    actions: list[str] = []
    if side is not None:
        if offer_status == OfferStatus.MATCHED and m.status == MatchStatus.CONFIRMED:
            actions.append("PROPOSE_ARRANGEMENT")
            if arrangement is not None and arrangement.status == ArrangementStatus.PROPOSED and arrangement.proposed_by_side != side:
                actions += ["ACCEPT_ARRANGEMENT", "REJECT_ARRANGEMENT"]
        if offer_status in CONTACT_EDITABLE and m.status == MatchStatus.CONFIRMED:
            actions.append("EDIT_CONTACT")
        if my_report is None:
            actions.append("REPORT_PROBLEM")
        if side == Side.DONOR and offer_status == OfferStatus.MATCHED:
            actions.append("CANCEL_OFFER")
    from app.modules.thc.service import page_fields

    thc = page_fields(session, m, o, side, principal)
    from app.modules.orr.service import may_review

    if side is not None and may_review(session, m.id, offer_status, principal.id):
        actions.append("REVIEW")  # 2.13 C10
    prefill_locations = {"CHARITY_COLLECTS": o.pickup_address_text, "DONOR_DELIVERS": r.address_text, "OTHER": ""}
    return {
        "id": m.id, "view": _view(m), "my_side": side, "offer_status": offer_status, "match_status": m.status,
        "offer": offer_public_out(session, o), "request": request_public_out(session, r),
        "offer_quantity": qty(o.quantity), "counted_quantity": qty(m.counted_quantity), "received_quantity": thc["received_quantity"],
        "donor": {"id": donor.id, "name": donor.name}, "receiver": {"id": receiver.id, "name": receiver.name},
        "pickup_location": _location(o.pickup_address_text, o.pickup_latitude, o.pickup_longitude) if reveal else None,
        "request_location": _location(r.address_text, r.latitude, r.longitude) if reveal else None,
        "arrangement": arrangement_out(arrangement, side, offer_status) if reveal else None,
        "arrangement_prefill": {"date": m.best_overlap_date, "start_time": m.best_overlap_start.strftime("%H:%M"),
                                "locations": prefill_locations},
        "handoff_contacts": [contact_out(c) for c in _contacts(session, m.id)] if reveal else [],
        "confirmations": thc["confirmations"], "outcome": thc["outcome"], "under_review": thc["under_review"],
        "conversation": {"can_read": can_read, "can_post": can_read and offer_status in ACTIVE_OFFER},
        "my_open_report": None if my_report is None else {"id": my_report.id, "status": my_report.status, "created_at": my_report.created_at},
        "allowed_actions": actions + thc["actions"],
        "timeline": sorted(_timeline(session, m) + thc["timeline"], key=lambda e: e["at"], reverse=True),
        "confirmed_at": m.confirmed_at,
    }


# ============================================================================ list and detail


@dataclass(frozen=True)
class HistoryFilters:
    """FR-DHT-04 (2.9 brief C2–C4): combinable filters and the sort."""

    category: str | None = None
    offer_status: str | None = None
    date_from: date | None = None
    date_to: date | None = None
    ascending: bool = False
    account_id: uuid.UUID | None = None


def list_donations(session: Session, principal: Principal, view: str, page: int, under_review: bool = False,
                   filters: HistoryFilters | None = None) -> dict[str, Any]:
    """FR-DHT-01/02/04/05: own donations only (administrators: all), by view, filtered and sorted."""
    from app.core.settings import get_platform_settings
    from app.modules.thc.models import DonationProgress

    f = filters or HistoryFilters()
    if f.date_from and f.date_to and f.date_from > f.date_to:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("to", "VALUE_OUT_OF_RANGE")])
    base = select(DonationMatch, Offer).join(Offer, Offer.id == DonationMatch.offer_id).where(DonationMatch.confirmed_at.is_not(None))
    if not principal.is_admin:
        base = base.where((DonationMatch.donor_id == principal.id) | (DonationMatch.receiver_id == principal.id))
    elif f.account_id is not None:
        base = base.where((DonationMatch.donor_id == f.account_id) | (DonationMatch.receiver_id == f.account_id))
    if f.category:
        base = base.where(Offer.category == f.category)
    if f.offer_status:
        base = base.where(Offer.status == f.offer_status)
    if f.date_from:  # Asia/Amman dates of confirmed_at, inclusive (GR-05)
        base = base.where(DonationMatch.confirmed_at >= amman_to_utc(f.date_from, time(0, 0)))
    if f.date_to:
        base = base.where(DonationMatch.confirmed_at < amman_to_utc(f.date_to + timedelta(days=1), time(0, 0)))
    under_review = under_review and principal.is_admin  # administrators only (openapi)
    if under_review:  # 2.7 C10: oldest Under Review first
        base = (base.join(DonationProgress, DonationProgress.match_id == DonationMatch.id, isouter=True)
                .where(Offer.status == OfferStatus.UNDER_REVIEW.value, DonationMatch.status == MatchStatus.CONFIRMED.value))
        order = [DonationProgress.under_review_since.asc().nulls_last(), DonationMatch.id]
    else:
        if view == "ACTIVE":  # FR-DHT-02: match CONFIRMED; offer Matched, Collected or Under Review
            base = base.where(DonationMatch.status == MatchStatus.CONFIRMED.value, Offer.status.in_(ACTIVE_OFFER))
        else:
            base = base.where(DonationMatch.status == {"COMPLETED": MatchStatus.COMPLETED.value, "CANCELLED": MatchStatus.CANCELLED.value}[view])
        order = ([DonationMatch.confirmed_at.asc(), DonationMatch.id.asc()] if f.ascending
                 else [DonationMatch.confirmed_at.desc(), DonationMatch.id.desc()])
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(*order).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).all()
    highlight_hours = get_platform_settings(session).under_review_highlight_days * 24
    items = []
    for m, o in rows:
        other_id = m.receiver_id if principal.is_admin or principal.id == m.donor_id else m.donor_id
        other = session.get(Account, other_id)
        items.append({"id": m.id, "view": _view(m), "offer_status": dcm_rules.effective_status(o), "match_status": m.status,
                      "item_name": o.item_name, "category": o.category, "offer_quantity": qty(o.quantity), "unit": o.unit,
                      "counterparty": {"id": other.id, "name": other.name}, "confirmed_at": m.confirmed_at})
        if principal.is_admin and o.status == OfferStatus.UNDER_REVIEW:
            from app.modules.thc.service import under_review_age

            age = under_review_age(session, m.id)
            items[-1].update(under_review_age_hours=age, highlight=age is not None and age > highlight_hours)
    return _page(total, items, page)


def detail(session: Session, principal: Principal, match_id: uuid.UUID) -> dict[str, Any]:
    return {"donation": donation_out(session, _donation(session, principal, match_id), principal)}


# ============================================================================ messages (FR-DCC-01/05)


def message_out(session: Session, msg: Message, viewer: uuid.UUID) -> dict[str, Any]:
    name = ADMIN_NAME if msg.sender_type == "ADMIN" else session.get(Account, msg.sender_id).name
    return {"id": msg.id, "sender_type": msg.sender_type, "sender_name": name, "mine": msg.sender_id == viewer, "body": msg.body,
            "created_at": msg.created_at}


def messages(session: Session, principal: Principal, match_id: uuid.UUID, page: int) -> dict[str, Any]:
    m = _donation(session, principal, match_id)
    _conversation_access(session, principal, m)
    base = select(Message).where(Message.match_id == m.id)
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(Message.created_at, Message.id).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return _page(total, [message_out(session, x, principal.id) for x in rows], page)


def post_message(session: Session, principal: Principal, match_id: uuid.UUID, crid: uuid.UUID, body: str) -> tuple[dict[str, Any], bool]:
    text = (body or "").strip()
    if not text:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("body", "FIELD_REQUIRED")])
    if len(text) > 1000:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("body", "LENGTH_INVALID")])
    session.rollback()
    m0 = _donation(session, principal, match_id)
    _conversation_access(session, principal, m0)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        if not principal.is_admin:
            lock_account_for_update(s, principal.id)
        again = s.execute(select(Message).where(Message.sender_id == principal.id, Message.client_request_id == crid)).scalar_one_or_none()
        if again is not None:  # GR-08: a repeat returns the stored message
            return message_out(s, again, principal.id), False
        o = T.lock_offer(s, m0.offer_id)
        status = dcm_rules.effective_status(o)
        if status not in ACTIVE_OFFER:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)  # read-only (AC-DCC-01)
        msg = Message(match_id=m0.id, sender_type="ADMIN" if principal.is_admin else "ORGANIZATION", sender_id=principal.id,
                      client_request_id=crid, body=text)
        s.add(msg)
        s.flush()
        sender_name = ADMIN_NAME if principal.is_admin else s.get(Account, principal.id).name
        to = [m0.donor_id, m0.receiver_id] if principal.is_admin else [_other(m0, _side(m0, principal.id))]
        for account_id in to:
            na.notify(s, [account_id], "NEW_MESSAGE", {"sender_name": sender_name}, ("MATCH", m0.id), dedupe_extra=str(msg.id))
        if principal.is_admin:
            write_admin_action(s, admin_id=principal.id, action="DONATION_MESSAGE", target_type="donation_match", target_id=m0.id,
                               details={"message_id": str(msg.id)})
        return message_out(s, msg, principal.id), True


# ============================================================================ arrangement (FR-DCC-02/04)


def _check_values(o: Offer, method: str, d: date, t: time, location: str | None, notes: str | None) -> tuple[str, str | None]:
    fields: list[FieldError] = []
    if amman_to_utc(d, t) < utcnow():
        fields.append(FieldError("date", "START_IN_PAST"))
    elif o.category in FOOD and o.expiry_date is not None and d > o.expiry_date:
        fields.append(FieldError("date", "VALUE_OUT_OF_RANGE"))  # D-21
    loc = (location or "").strip()
    if not loc:
        fields.append(FieldError("location_text", "FIELD_REQUIRED"))
    elif len(loc) > 200:
        fields.append(FieldError("location_text", "LENGTH_INVALID"))
    note = (notes or "").strip() or None
    if note is not None and len(note) > 500:
        fields.append(FieldError("notes", "LENGTH_INVALID"))
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)
    return loc, note


def _lock_arrangement(s: Session, match_id: uuid.UUID) -> Arrangement | None:
    return s.execute(select(Arrangement).where(Arrangement.match_id == match_id).with_for_update(key_share=True)
                     .execution_options(populate_existing=True)).scalar_one_or_none()


def _party_donation(session: Session, principal: Principal, match_id: uuid.UUID) -> tuple[DonationMatch, str]:
    """A donation of which the caller is a party (administrators: FORBIDDEN for party-only actions)."""
    m = _donation(session, principal, match_id)
    if principal.is_admin:
        raise AppError(ErrorCode.FORBIDDEN)
    return m, _side(m, principal.id)


def propose(session: Session, principal: Principal, match_id: uuid.UUID, method: str, d: date, t: time, location: str | None,
            notes: str | None, expected_version: int | None) -> dict[str, Any]:
    session.rollback()
    m0, side = _party_donation(session, principal, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        o = T.lock_offer(s, m0.offer_id)
        status = dcm_rules.effective_status(o)
        m = s.get(DonationMatch, m0.id, populate_existing=True)
        if status != OfferStatus.MATCHED or m.status != MatchStatus.CONFIRMED:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
        loc, note = _check_values(o, method, d, t, location, notes)
        a = _lock_arrangement(s, m.id)
        if a is not None and expected_version != a.version:
            raise AppError("ARRANGEMENT_CHANGED", current_version=a.version)
        now = utcnow()
        new = {"transport_method": method, "date": d.isoformat(), "start_time": t.strftime("%H:%M"), "location_text": loc, "notes": note}
        previous = agreed_of(a) if a is not None else None
        if a is None:
            a = Arrangement(match_id=m.id, status=ArrangementStatus.PROPOSED.value, version=1, proposed_by_side=side, proposed_by_id=principal.id,
                            p_method=method, p_date=d, p_time=t, p_location=loc, p_notes=note, created_at=now, updated_at=now)
            s.add(a)
        else:
            a.status, a.version, a.proposed_by_side, a.proposed_by_id = ArrangementStatus.PROPOSED.value, a.version + 1, side, principal.id
            a.p_method, a.p_date, a.p_time, a.p_location, a.p_notes, a.reject_reason, a.updated_at = method, d, t, loc, note, None, now
        s.flush()
        changed = previous is not None  # a change of an agreement keeps agreed_* in force (C-06)
        s.add(ArrangementLog(match_id=m.id, event="CHANGED" if changed else "PROPOSED", side=side, actor_id=principal.id,
                             version_after=a.version, old_values=previous, new_values=new))
        other = _other(m, side)
        if changed:  # AC-DCC-03: previous and new values
            na.notify(s, [other], "ARRANGEMENT_CHANGED", {"previous": previous, "new": new}, ("MATCH", m.id), dedupe_extra=str(a.version))
        else:
            na.notify(s, [other], "ARRANGEMENT_PROPOSED", {"date": new["date"], "start_time": new["start_time"]}, ("MATCH", m.id),
                      dedupe_extra=str(a.version))
        s.flush()
        return {"arrangement": arrangement_out(a, side, status)}


def _open_response(s: Session, principal: Principal, m0: DonationMatch, side: str, expected_version: int) -> tuple[Arrangement, str]:
    lock_account_for_update(s, principal.id)
    o = T.lock_offer(s, m0.offer_id)
    status = dcm_rules.effective_status(o)
    a = _lock_arrangement(s, m0.id)
    if a is None:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
    if a.version != expected_version:
        raise AppError("ARRANGEMENT_CHANGED", current_version=a.version)
    if status != OfferStatus.MATCHED or a.status != ArrangementStatus.PROPOSED or a.proposed_by_side == side:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=a.status if status == OfferStatus.MATCHED else status)
    return a, status


def accept(session: Session, principal: Principal, match_id: uuid.UUID, expected_version: int) -> dict[str, Any]:
    session.rollback()
    m0, side = _party_donation(session, principal, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        a, status = _open_response(s, principal, m0, side, expected_version)
        if s.get(HandoffContact, (m0.id, side)) is None:
            raise AppError("HANDOFF_CONTACT_REQUIRED")
        now = utcnow()
        previous = agreed_of(a)
        a.agreed_method, a.agreed_date, a.agreed_time, a.agreed_location, a.agreed_notes = a.p_method, a.p_date, a.p_time, a.p_location, a.p_notes
        a.agreed_at, a.status, a.version, a.updated_at = now, ArrangementStatus.AGREED.value, a.version + 1, now
        s.flush()
        s.add(ArrangementLog(match_id=m0.id, event="AGREED", side=side, actor_id=principal.id, version_after=a.version,
                             old_values=previous, new_values=agreed_of(a)))
        na.notify(s, [_other(m0, side)], "ARRANGEMENT_AGREED", {"date": a.agreed_date.isoformat(), "start_time": a.agreed_time.strftime("%H:%M")},
                  ("MATCH", m0.id), dedupe_extra=str(a.version))
        s.flush()
        return {"arrangement": arrangement_out(a, side, status)}


def reject(session: Session, principal: Principal, match_id: uuid.UUID, expected_version: int, reason: str | None) -> dict[str, Any]:
    text = (reason or "").strip() or None
    if text is not None and len(text) > 500:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "LENGTH_INVALID")])
    session.rollback()
    m0, side = _party_donation(session, principal, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        a, status = _open_response(s, principal, m0, side, expected_version)
        rejected = proposal_of(a)
        a.status, a.version, a.reject_reason, a.updated_at = ArrangementStatus.REJECTED.value, a.version + 1, text, utcnow()
        s.flush()
        s.add(ArrangementLog(match_id=m0.id, event="REJECTED", side=side, actor_id=principal.id, version_after=a.version,
                             old_values=rejected, reason=text))
        na.notify(s, [_other(m0, side)], "ARRANGEMENT_REJECTED", {"reason": text}, ("MATCH", m0.id), dedupe_extra=str(a.version))
        s.flush()
        return {"arrangement": arrangement_out(a, side, status)}


# ============================================================================ handoff contact (FR-DCC-03)


def set_contact(session: Session, principal: Principal, match_id: uuid.UUID, name: str | None, phone: str | None) -> dict[str, Any]:
    n = (name or "").strip()
    p = re.sub(r"[\s-]", "", phone or "")
    fields = []
    if not 2 <= len(n) <= 100:
        fields.append(FieldError("name", "LENGTH_INVALID"))
    if not PHONE.match(p):
        fields.append(FieldError("phone", "PHONE_INVALID"))
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)
    session.rollback()
    m0, side = _party_donation(session, principal, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        o = T.lock_offer(s, m0.offer_id)
        status = dcm_rules.effective_status(o)
        m = s.get(DonationMatch, m0.id, populate_existing=True)
        if status not in CONTACT_EDITABLE or m.status != MatchStatus.CONFIRMED:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
        c = s.execute(select(HandoffContact).where(HandoffContact.match_id == m.id, HandoffContact.side == side)
                      .with_for_update(key_share=True)).scalar_one_or_none()
        old = None if c is None else {"name": c.name, "phone": c.phone}
        now = utcnow()
        if c is None:
            c = HandoffContact(match_id=m.id, side=side, name=n, phone=p, updated_at=now)
            s.add(c)
        elif old == {"name": n, "phone": p}:
            return {"contact": contact_out(c)}  # no-op edit changes nothing (GR-08)
        else:
            c.name, c.phone, c.updated_at = n, p, now
        s.flush()
        s.add(ArrangementLog(match_id=m.id, event="CONTACT_SET", side=side, actor_id=principal.id, old_values=old,
                             new_values={"name": n, "phone": p}))
        s.flush()
        return {"contact": contact_out(c)}


# ============================================================================ problem report (FR-DCC-06)


def report_out(r: Report) -> dict[str, Any]:
    return {"id": r.id, "status": r.status, "created_at": r.created_at}


def report(session: Session, principal: Principal, match_id: uuid.UUID, crid: uuid.UUID, problem_type: str,
           description: str | None) -> tuple[dict[str, Any], bool]:
    text = (description or "").strip()
    if not 10 <= len(text) <= 1000:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("description", "LENGTH_INVALID")])
    session.rollback()
    m0, _ = _party_donation(session, principal, match_id)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            lock_account_for_update(s, principal.id)
            again = s.execute(select(Report).where(Report.reporter_id == principal.id, Report.client_request_id == crid)).scalar_one_or_none()
            if again is not None:
                return {"report": report_out(again)}, False
            if unresolved_report_exists(s, m0.id, principal.id):
                raise AppError("ALREADY_EXISTS")
            r = Report(type="DONATION", match_id=m0.id, reporter_id=principal.id, client_request_id=crid, problem_type=problem_type,
                       description=text, status=ReportStatus.OPEN.value)
            s.add(r)
            s.flush()
            write_status_log(s, ReportStatusLog, report_id=r.id, from_status=None, to_status=ReportStatus.OPEN.value, event="FILED",
                             actor_type=ActorType.ORGANIZATION, actor_id=principal.id)
            na.notify(s, [principal.id], "REPORT_RECEIVED", {"report_id": str(r.id)}, ("MATCH", m0.id), dedupe_extra=str(r.id))
            stubs.report_filed(s, r.id)
            s.flush()
            return {"report": report_out(r)}, True
    except IntegrityError as e:  # two reports at the same moment: report_open_donation_uq decides
        raise AppError("ALREADY_EXISTS") from e

