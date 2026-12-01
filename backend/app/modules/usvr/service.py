"""Module 2.16 — Volunteer Opportunities and Applications (docs/contracts/usvr.md, brief C1–C11)."""

from __future__ import annotations

import re
import uuid
from datetime import date, datetime, time
from decimal import Decimal
from typing import Any

from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import REASON_MAX, ActorType, write_status_log
from app.core.auth.models import Account, AccountStatus, Kind, OrgType, Role
from app.core.clock import amman_to_utc, amman_today, utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError, register_error_codes
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules import na
from app.modules.aidm import scoring as S
from app.modules.ovam.service import public_profile
from app.modules.usvr.models import (
    Application,
    ApplicationStatus,
    ApplicationStatusLog,
    Opportunity,
    OpportunityEdit,
    OpportunityStatus,
    OpportunityStatusLog,
)

register_error_codes(
    {"OPPORTUNITY_CHANGED": 409, "CONFIRMATION_REQUIRED": 409, "PARTICIPANTS_BELOW_MINIMUM": 400, "ALREADY_EXISTS": 409},
    {"OPPORTUNITY_CHANGED": "The opportunity was changed by someone else.",
     "CONFIRMATION_REQUIRED": "Accepting goes over the number needed; confirm to continue.",
     "PARTICIPANTS_BELOW_MINIMUM": "Independent volunteers need at least 5 participants."},
)

PHONE = re.compile(r"^\+?[0-9]{8,15}$")
ACTIVE = (OpportunityStatus.OPEN.value, OpportunityStatus.FILLED.value)
MIN_INDEPENDENT = 5  # D-04, fixed
LOCATION_FIELDS = {"date", "start_time", "end_time", "address_text", "latitude", "longitude"}


def _field(name: str, code: str) -> AppError:
    return AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(name, code)])


# ============================================================================ time (C1)


def start_of(o: Opportunity) -> datetime:
    return amman_to_utc(o.date, o.start_time)


def end_of(o: Opportunity) -> datetime:
    return amman_to_utc(o.date, o.end_time)


def started(o: Opportunity) -> bool:
    return start_of(o) <= utcnow()


# ============================================================================ output


def accepted_participants(session: Session, opportunity_id: uuid.UUID) -> int:
    return session.execute(select(func.coalesce(func.sum(Application.participant_count), 0)).where(
        Application.opportunity_id == opportunity_id, Application.status == ApplicationStatus.ACCEPTED.value)).scalar_one()


def _charity_ref(session: Session, charity_id: uuid.UUID) -> dict[str, Any]:
    try:
        return public_profile(session, charity_id)
    except AppError:  # a restricted charity: name only, for its history and the administrators
        a = session.get(Account, charity_id)
        return {"id": a.id, "name": a.name, "org_type": a.org_type, "kind": None, "description": None, "logo_url": None, "tags": [], "rating": None}


def _km(viewer: Account | None, o: Opportunity) -> int | None:
    if viewer is None or viewer.org_type != OrgType.VOLUNTEER_PROVIDER.value or viewer.latitude is None or viewer.longitude is None:
        return None
    return S.approx_km(S.haversine_km(float(viewer.latitude), float(viewer.longitude), o.latitude, o.longitude))


def opportunity_out(session: Session, o: Opportunity, viewer: Account | None = None) -> dict[str, Any]:
    mine = None
    if viewer is not None and viewer.org_type == OrgType.VOLUNTEER_PROVIDER.value:
        mine = session.execute(select(Application.id).where(Application.opportunity_id == o.id, Application.provider_id == viewer.id)).scalar_one_or_none()
    return {
        "id": o.id, "charity": _charity_ref(session, o.charity_id), "status": o.status, "version": o.version,
        "accepted_participants": accepted_participants(session, o.id), "approx_distance_km": _km(viewer, o), "my_application_id": mine,
        "cancel_reason": o.cancel_reason, "created_at": o.created_at, "title": o.title, "activity_description": o.activity_description,
        "responsibilities": o.responsibilities, "volunteers_needed": o.volunteers_needed, "address_text": o.address_text,
        "latitude": o.latitude, "longitude": o.longitude, "date": o.date, "start_time": o.start_time.strftime("%H:%M"),
        "end_time": o.end_time.strftime("%H:%M"), "required_skills": o.required_skills, "minimum_age": o.minimum_age,
    }


def application_out(session: Session, a: Application, viewer_id: uuid.UUID | None) -> dict[str, Any]:
    o = session.get(Opportunity, a.opportunity_id)
    p = session.get(Account, a.provider_id)
    contact = None
    if a.status == ApplicationStatus.ACCEPTED.value:  # FR-USVR-07/12: contacts only after acceptance
        if viewer_id == a.provider_id:
            c = session.get(Account, o.charity_id)
            contact = {"name": c.contact_person_name, "phone": c.phone}
        else:
            contact = {"name": a.contact_name, "phone": a.contact_phone}
    return {"id": a.id, "opportunity_id": a.opportunity_id, "opportunity_title": o.title,
            "provider": {"id": p.id, "name": p.name, "kind": p.kind}, "participant_count": a.participant_count, "note": a.note,
            "status": a.status, "decision_reason": a.decision_reason, "attended_count": a.attended_count, "counterpart_contact": contact,
            "created_at": a.created_at}


def _page(total: int, items: list[Any], page: int) -> dict[str, Any]:
    return {"items": items, "page": page, "page_size": PAGE_SIZE, "total": total}


# ============================================================================ validation (C2)


def _text(values: dict[str, Any], key: str, lo: int, hi: int, required: bool = True) -> str | None:
    v = values.get(key)
    v = v.strip() if isinstance(v, str) else v
    if v is None or v == "":
        if required:
            raise _field(key, FieldCode.FIELD_REQUIRED)
        return None
    if not isinstance(v, str):
        raise _field(key, FieldCode.INVALID_FORMAT)
    if not lo <= len(v) <= hi:
        raise _field(key, FieldCode.LENGTH_INVALID)
    return v


def _int(values: dict[str, Any], key: str, lo: int, hi: int, required: bool = True) -> int | None:
    v = values.get(key)
    if v is None:
        if required:
            raise _field(key, FieldCode.FIELD_REQUIRED)
        return None
    if isinstance(v, bool) or not isinstance(v, int):
        raise _field(key, FieldCode.INVALID_FORMAT)
    if not lo <= v <= hi:
        raise _field(key, FieldCode.VALUE_OUT_OF_RANGE)
    return v


def _hhmm(values: dict[str, Any], key: str) -> time:
    v = values.get(key)
    if v is None:
        raise _field(key, FieldCode.FIELD_REQUIRED)
    if not isinstance(v, str) or not re.fullmatch(r"([01][0-9]|2[0-3]):[0-5][0-9]", v):
        raise _field(key, FieldCode.INVALID_FORMAT)
    return time(int(v[:2]), int(v[3:]))


def _check(values: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {
        "title": _text(values, "title", 5, 100),
        "activity_description": _text(values, "activity_description", 1, 1000),
        "responsibilities": _text(values, "responsibilities", 1, 1000),
        "volunteers_needed": _int(values, "volunteers_needed", 1, 500),
        "address_text": _text(values, "address_text", 1, 200),
        "required_skills": _text(values, "required_skills", 1, 300, required=False),
        "minimum_age": _int(values, "minimum_age", 5, 99, required=False),
    }
    for key, bound in (("latitude", 90), ("longitude", 180)):
        v = values.get(key)
        if v is None:
            raise _field(key, FieldCode.FIELD_REQUIRED)
        if isinstance(v, bool) or not isinstance(v, (int, float, Decimal)):
            raise _field(key, FieldCode.INVALID_FORMAT)
        if not -bound <= float(v) <= bound:
            raise _field(key, FieldCode.VALUE_OUT_OF_RANGE)
        out[key] = float(v)
    d = values.get("date")
    if d is None:
        raise _field("date", FieldCode.FIELD_REQUIRED)
    if isinstance(d, str):
        try:
            d = date.fromisoformat(d)
        except ValueError as e:
            raise _field("date", FieldCode.INVALID_FORMAT) from e
    if d < amman_today():
        raise _field("date", FieldCode.VALUE_OUT_OF_RANGE)
    out["date"] = d
    out["start_time"], out["end_time"] = _hhmm(values, "start_time"), _hhmm(values, "end_time")
    if out["end_time"] <= out["start_time"]:
        raise _field("end_time", FieldCode.VALUE_OUT_OF_RANGE)
    return out


# ============================================================================ access


def _viewer(session: Session, principal: Principal) -> Account | None:
    return None if principal.is_admin else session.get(Account, principal.id)


def _visible(session: Session, principal: Principal, o: Opportunity | None) -> Opportunity:
    """C8: owner, administrators, providers while Open/Filled and not started or when they applied; else 404."""
    if o is None:
        raise AppError(ErrorCode.NOT_FOUND)
    if principal.is_admin or o.charity_id == principal.id:
        return o
    if principal.org_type == OrgType.VOLUNTEER_PROVIDER.value:
        applied = session.execute(select(Application.id).where(Application.opportunity_id == o.id,
                                                               Application.provider_id == principal.id)).first() is not None
        charity_ok = session.get(Account, o.charity_id).status == AccountStatus.APPROVED.value
        if applied or (o.status in ACTIVE and not started(o) and charity_ok):
            return o
    raise AppError(ErrorCode.NOT_FOUND)


def _own(session: Session, principal: Principal, opportunity_id: uuid.UUID) -> Opportunity:
    o = session.get(Opportunity, opportunity_id)
    if o is None or o.charity_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    return o


def _log_opp(s: Session, o: Opportunity, old: str | None, new: str, event: str, actor_type: ActorType, actor_id: uuid.UUID | None,
             reason: str | None = None) -> None:
    write_status_log(s, OpportunityStatusLog, opportunity_id=o.id, from_status=old, to_status=new, event=event, actor_type=actor_type,
                     actor_id=actor_id, reason=reason)


def _set_app(s: Session, a: Application, new: str, event: str, actor_id: uuid.UUID, reason: str | None = None) -> None:
    old = a.status
    a.status = new
    a.updated_at = utcnow()
    write_status_log(s, ApplicationStatusLog, application_id=a.id, from_status=old, to_status=new, event=event,
                     actor_type=ActorType.ORGANIZATION, actor_id=actor_id, reason=reason)


def _reevaluate(s: Session, o: Opportunity, actor_id: uuid.UUID, event: str) -> None:
    """FILLED ⇔ accepted ≥ needed while active (FR-USVR-07, SD v2.2)."""
    if o.status not in ACTIVE:
        return
    s.flush()
    want = OpportunityStatus.FILLED.value if accepted_participants(s, o.id) >= o.volunteers_needed else OpportunityStatus.OPEN.value
    if want != o.status:
        _log_opp(s, o, o.status, want, event, ActorType.ORGANIZATION, actor_id)
        o.status = want


def _notify(s: Session, recipients: list[uuid.UUID], event: str, o: Opportunity, extra: str) -> None:
    if recipients:
        na.notify(s, list(dict.fromkeys(recipients)), event, {"opportunity_id": str(o.id), "title": o.title}, ("OPPORTUNITY", o.id),
                  dedupe_extra=extra)


def _providers_of(s: Session, o: Opportunity) -> list[uuid.UUID]:
    return list(s.execute(select(Application.provider_id).where(
        Application.opportunity_id == o.id, Application.status.in_([ApplicationStatus.PENDING.value, ApplicationStatus.ACCEPTED.value]))).scalars())


# ============================================================================ opportunities


def create(session: Session, principal: Principal, crid: uuid.UUID, values: dict[str, Any]) -> tuple[dict[str, Any], bool]:
    session.rollback()
    again = session.execute(select(Opportunity).where(Opportunity.charity_id == principal.id, Opportunity.client_request_id == crid)).scalar_one_or_none()
    if again is not None:
        return {"opportunity": opportunity_out(session, again)}, False
    checked = _check(values)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            lock_account_for_update(s, principal.id)
            o = Opportunity(charity_id=principal.id, client_request_id=crid, status=OpportunityStatus.OPEN.value, version=1, **checked)
            s.add(o)
            s.flush()
            _log_opp(s, o, None, o.status, "PUBLISHED", ActorType.ORGANIZATION, principal.id)
            providers = list(s.execute(select(Account.id).where(Account.role == Role.ORG.value, Account.status == AccountStatus.APPROVED.value,
                                                                Account.org_type == OrgType.VOLUNTEER_PROVIDER.value)).scalars())
            _notify(s, providers, "OPPORTUNITY_PUBLISHED", o, str(o.id))
            return {"opportunity": opportunity_out(s, o)}, True
    except IntegrityError:  # the same client_request_id at the same moment
        session.rollback()
        again = session.execute(select(Opportunity).where(Opportunity.charity_id == principal.id, Opportunity.client_request_id == crid)).scalar_one()
        return {"opportunity": opportunity_out(session, again)}, False


def _values_of(o: Opportunity) -> dict[str, Any]:
    return {"title": o.title, "activity_description": o.activity_description, "responsibilities": o.responsibilities,
            "volunteers_needed": o.volunteers_needed, "address_text": o.address_text, "latitude": o.latitude, "longitude": o.longitude,
            "date": o.date, "start_time": o.start_time, "end_time": o.end_time, "required_skills": o.required_skills, "minimum_age": o.minimum_age}


def _json(v: dict[str, Any]) -> dict[str, Any]:
    return {k: (x.isoformat() if isinstance(x, (date, time)) else x) for k, x in v.items()}


def update(session: Session, principal: Principal, opportunity_id: uuid.UUID, patch: dict[str, Any]) -> dict[str, Any]:
    expected = patch.pop("expected_version", None)
    if expected is None:
        raise _field("expected_version", FieldCode.FIELD_REQUIRED)
    session.rollback()
    _own(session, principal, opportunity_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        o = lock_in_order(s, [(Opportunity, opportunity_id)])[(Opportunity, opportunity_id)]
        if o.status not in ACTIVE or not amman_today() < o.date:  # editable before the date (FR-USVR-09)
            raise AppError(ErrorCode.INVALID_STATUS, current_status=o.status)
        if o.version != expected:
            raise AppError("OPPORTUNITY_CHANGED", current_version=o.version)
        old = _values_of(o)
        merged = {**_json(old), **{k: v for k, v in patch.items()}}
        if "start_time" not in patch:
            merged["start_time"] = o.start_time.strftime("%H:%M")
        if "end_time" not in patch:
            merged["end_time"] = o.end_time.strftime("%H:%M")
        if "date" not in patch:
            merged["date"] = o.date.isoformat()
        new = _check(merged)
        if new["volunteers_needed"] < accepted_participants(s, o.id):
            raise _field("volunteers_needed", FieldCode.VALUE_OUT_OF_RANGE)
        changed = {k for k in new if new[k] != old[k]}
        if not changed:
            return {"opportunity": opportunity_out(s, o)}  # a no-op edit (GR-08)
        for k in changed:
            setattr(o, k, new[k])
        o.version += 1
        o.updated_at = utcnow()
        s.add(OpportunityEdit(opportunity_id=o.id, actor_id=principal.id, old_values=_json({k: old[k] for k in changed}),
                              new_values=_json({k: new[k] for k in changed})))
        _reevaluate(s, o, principal.id, "EDITED")
        if changed & LOCATION_FIELDS:
            _notify(s, _providers_of(s, o), "OPPORTUNITY_CHANGED", o, f"v{o.version}")
        return {"opportunity": opportunity_out(s, o)}


def cancel(session: Session, principal: Principal, opportunity_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    text = (reason or "").strip()
    if not text:
        raise _field("reason", "REASON_REQUIRED")
    if len(text) > REASON_MAX:
        raise _field("reason", FieldCode.LENGTH_INVALID)
    session.rollback()
    _own(session, principal, opportunity_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        o = lock_in_order(s, [(Opportunity, opportunity_id)])[(Opportunity, opportunity_id)]
        if o.status not in ACTIVE:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=o.status)
        recipients = []
        for a in s.execute(select(Application).where(Application.opportunity_id == o.id, Application.status.in_(
                [ApplicationStatus.PENDING.value, ApplicationStatus.ACCEPTED.value])).order_by(Application.id).with_for_update()).scalars():
            _set_app(s, a, ApplicationStatus.CANCELLED.value, "OPPORTUNITY_CANCELLED", principal.id, text)
            recipients.append(a.provider_id)
        _log_opp(s, o, o.status, OpportunityStatus.CANCELLED.value, "CANCELLED", ActorType.ORGANIZATION, principal.id, text)
        o.status = OpportunityStatus.CANCELLED.value
        o.cancel_reason = text
        o.updated_at = utcnow()
        _notify(s, recipients, "OPPORTUNITY_CANCELLED", o, "cancelled")
        return {"opportunity": opportunity_out(s, o)}


def complete(session: Session, principal: Principal, opportunity_id: uuid.UUID, attendance: list[dict[str, Any]]) -> dict[str, Any]:
    session.rollback()
    _own(session, principal, opportunity_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        o = lock_in_order(s, [(Opportunity, opportunity_id)])[(Opportunity, opportunity_id)]
        if o.status not in ACTIVE or end_of(o) > utcnow():
            raise AppError(ErrorCode.INVALID_STATUS, current_status=o.status)
        accepted = {a.id: a for a in s.execute(select(Application).where(Application.opportunity_id == o.id,
                                                                         Application.status == ApplicationStatus.ACCEPTED.value)
                                               .order_by(Application.id).with_for_update()).scalars()}
        ids = [str(x.get("application_id")) for x in attendance]
        if sorted(ids) != sorted(str(i) for i in accepted) or len(set(ids)) != len(ids):
            raise _field("attendance", FieldCode.VALUE_OUT_OF_RANGE)
        for i, x in enumerate(attendance):
            a = accepted[uuid.UUID(str(x["application_id"]))]
            n = x.get("attended_count")
            if isinstance(n, bool) or not isinstance(n, int) or not 0 <= n <= a.participant_count:
                raise _field(f"attendance[{i}].attended_count", FieldCode.VALUE_OUT_OF_RANGE)
            a.attended_count = n
            a.updated_at = utcnow()
        for a in s.execute(select(Application).where(Application.opportunity_id == o.id, Application.status == ApplicationStatus.PENDING.value)
                           .order_by(Application.id).with_for_update()).scalars():
            _set_app(s, a, ApplicationStatus.CLOSED.value, "OPPORTUNITY_COMPLETED", principal.id)  # SD v2.2, provisional (U-09)
        _log_opp(s, o, o.status, OpportunityStatus.COMPLETED.value, "COMPLETED", ActorType.ORGANIZATION, principal.id)
        o.status = OpportunityStatus.COMPLETED.value
        o.updated_at = utcnow()
        return {"opportunity": opportunity_out(s, o)}


def get(session: Session, principal: Principal, opportunity_id: uuid.UUID) -> dict[str, Any]:
    o = _visible(session, principal, session.get(Opportunity, opportunity_id))
    return {"opportunity": opportunity_out(session, o, _viewer(session, principal))}


def browse(session: Session, principal: Principal, q: str | None, date_from: date | None, date_to: date | None, max_km: int | None,
           page: int) -> dict[str, Any]:
    """FR-USVR-04 / C9: OPEN, not started, Approved charities; soonest first."""
    if date_from and date_to and date_to < date_from:
        raise _field("to", FieldCode.VALUE_OUT_OF_RANGE)
    viewer = session.get(Account, principal.id)
    today = amman_today()
    query = (select(Opportunity).join(Account, Account.id == Opportunity.charity_id)
             .where(Opportunity.status == OpportunityStatus.OPEN.value, Opportunity.date >= today,
                    Account.status == AccountStatus.APPROVED.value))
    if q and q.strip():
        like = f"%{q.strip()}%"
        query = query.where(or_(Opportunity.title.ilike(like), Opportunity.activity_description.ilike(like),
                                Opportunity.responsibilities.ilike(like), Account.name.ilike(like)))
    if date_from:
        query = query.where(Opportunity.date >= date_from)
    if date_to:
        query = query.where(Opportunity.date <= date_to)
    rows = [o for o in session.execute(query.order_by(Opportunity.date, Opportunity.start_time, Opportunity.id)).scalars() if not started(o)]
    if max_km is not None and viewer.latitude is not None and viewer.longitude is not None:  # only with a pin
        rows = [o for o in rows if S.haversine_km(float(viewer.latitude), float(viewer.longitude), o.latitude, o.longitude) <= max_km]
    items = [opportunity_out(session, o, viewer) for o in rows[(page - 1) * PAGE_SIZE: page * PAGE_SIZE]]
    return _page(len(rows), items, page)


def mine(session: Session, principal: Principal, status: str | None, page: int) -> dict[str, Any]:
    where = [Opportunity.charity_id == principal.id] + ([Opportunity.status == status] if status else [])
    total = session.execute(select(func.count(Opportunity.id)).where(*where)).scalar_one()
    rows = session.execute(select(Opportunity).where(*where).order_by(Opportunity.date.desc(), Opportunity.start_time.desc(), Opportunity.id)
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return _page(total, [opportunity_out(session, o) for o in rows], page)


def admin_list(session: Session, status: str | None, charity_id: uuid.UUID | None, page: int) -> dict[str, Any]:
    where = ([Opportunity.status == status] if status else []) + ([Opportunity.charity_id == charity_id] if charity_id else [])
    total = session.execute(select(func.count(Opportunity.id)).where(*where)).scalar_one()
    rows = session.execute(select(Opportunity).where(*where).order_by(Opportunity.created_at.desc(), Opportunity.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return _page(total, [opportunity_out(session, o) for o in rows], page)


# ============================================================================ applications


def applications(session: Session, principal: Principal, opportunity_id: uuid.UUID, page: int) -> dict[str, Any]:
    o = session.get(Opportunity, opportunity_id)
    if o is None or not (principal.is_admin or o.charity_id == principal.id):
        raise AppError(ErrorCode.NOT_FOUND)
    where = [Application.opportunity_id == o.id]
    total = session.execute(select(func.count(Application.id)).where(*where)).scalar_one()
    rows = session.execute(select(Application).where(*where).order_by(Application.created_at, Application.id)
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return _page(total, [application_out(session, a, principal.id) for a in rows], page)


def my_applications(session: Session, principal: Principal, status: str | None, page: int) -> dict[str, Any]:
    where = [Application.provider_id == principal.id] + ([Application.status == status] if status else [])
    total = session.execute(select(func.count(Application.id)).where(*where)).scalar_one()
    rows = session.execute(select(Application).where(*where).order_by(Application.created_at.desc(), Application.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return _page(total, [application_out(session, a, principal.id) for a in rows], page)


def apply(session: Session, principal: Principal, opportunity_id: uuid.UUID, crid: uuid.UUID, values: dict[str, Any]) -> tuple[dict[str, Any], bool]:
    session.rollback()
    again = session.execute(select(Application).where(Application.provider_id == principal.id, Application.client_request_id == crid)).scalar_one_or_none()
    if again is not None:
        return {"application": application_out(session, again, principal.id)}, False
    o0 = _visible(session, principal, session.get(Opportunity, opportunity_id))
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            me = lock_account_for_update(s, principal.id)  # the declared count is read here (GR-03)
            o = lock_in_order(s, [(Opportunity, o0.id)])[(Opportunity, o0.id)]
            if o.status != OpportunityStatus.OPEN.value or started(o):
                raise AppError(ErrorCode.INVALID_STATUS, current_status=o.status)
            count = values.get("participant_count")
            if count is None:
                raise _field("participant_count", FieldCode.FIELD_REQUIRED)
            if isinstance(count, bool) or not isinstance(count, int):
                raise _field("participant_count", FieldCode.INVALID_FORMAT)
            independent = me.kind == Kind.INDEPENDENT.value
            if independent and ((me.participant_count or 0) < MIN_INDEPENDENT or count < MIN_INDEPENDENT):
                raise AppError("PARTICIPANTS_BELOW_MINIMUM")  # AC-USVR-01
            if count < 1 or count > o.volunteers_needed or (independent and count > me.participant_count):
                raise _field("participant_count", FieldCode.VALUE_OUT_OF_RANGE)
            note = _text(values, "note", 1, 500, required=False)
            name = _text(values, "contact_name", 2, 100)
            phone = (values.get("contact_phone") or "").strip()
            if not phone:
                raise _field("contact_phone", FieldCode.FIELD_REQUIRED)
            if not PHONE.match(phone):
                raise _field("contact_phone", FieldCode.INVALID_FORMAT)
            if values.get("declaration_accepted") is not True:
                raise _field("declaration_accepted", FieldCode.FIELD_REQUIRED)
            if s.execute(select(Application.id).where(Application.opportunity_id == o.id, Application.provider_id == me.id)).first():
                raise AppError("ALREADY_EXISTS")
            a = Application(opportunity_id=o.id, provider_id=me.id, client_request_id=crid, participant_count=count, note=note,
                            contact_name=name, contact_phone=phone, declaration_accepted=True, status=ApplicationStatus.PENDING.value)
            s.add(a)
            s.flush()
            write_status_log(s, ApplicationStatusLog, application_id=a.id, from_status=None, to_status=a.status, event="SUBMITTED",
                             actor_type=ActorType.ORGANIZATION, actor_id=me.id)
            _notify(s, [o.charity_id], "APPLICATION_RECEIVED", o, str(a.id))
            return {"application": application_out(s, a, principal.id)}, True
    except IntegrityError as e:  # application_provider_uq / client_request_uq decide between two at the same moment
        session.rollback()
        again = session.execute(select(Application).where(Application.provider_id == principal.id, Application.client_request_id == crid)).scalar_one_or_none()
        if again is not None:
            return {"application": application_out(session, again, principal.id)}, False
        raise AppError("ALREADY_EXISTS") from e


def _decidable(session: Session, principal: Principal, application_id: uuid.UUID) -> tuple[Application, Opportunity]:
    a0 = session.get(Application, application_id)
    if a0 is None:
        raise AppError(ErrorCode.NOT_FOUND)
    o0 = session.get(Opportunity, a0.opportunity_id)
    if o0.charity_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    return a0, o0


def _locked_pair(s: Session, a_id: uuid.UUID, o_id: uuid.UUID) -> tuple[Application, Opportunity]:
    rows = lock_in_order(s, [(Opportunity, o_id), (Application, a_id)])  # other rows, ascending id (GR-06)
    return rows[(Application, a_id)], rows[(Opportunity, o_id)]


def decide(session: Session, principal: Principal, application_id: uuid.UUID, accept: bool, confirm_over_capacity: bool = False,
           reason: str | None = None) -> dict[str, Any]:
    text = (reason or "").strip() or None
    if text and len(text) > REASON_MAX:
        raise _field("reason", FieldCode.LENGTH_INVALID)
    session.rollback()
    a0, o0 = _decidable(session, principal, application_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        a, o = _locked_pair(s, a0.id, o0.id)
        if a.status != ApplicationStatus.PENDING.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=a.status)
        if o.status not in ACTIVE or started(o):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=o.status)
        if accept:
            if accepted_participants(s, o.id) + a.participant_count > o.volunteers_needed and not confirm_over_capacity:
                raise AppError("CONFIRMATION_REQUIRED")
            _set_app(s, a, ApplicationStatus.ACCEPTED.value, "ACCEPTED", principal.id)
            _reevaluate(s, o, principal.id, "ACCEPTED_APPLICATION")
            _notify(s, [a.provider_id], "APPLICATION_ACCEPTED", o, str(a.id))
        else:
            _set_app(s, a, ApplicationStatus.REJECTED.value, "REJECTED", principal.id, text)
            a.decision_reason = text
            _notify(s, [a.provider_id], "APPLICATION_REJECTED", o, str(a.id))
        return {"application": application_out(s, a, principal.id)}


def withdraw(session: Session, principal: Principal, application_id: uuid.UUID) -> dict[str, Any]:
    session.rollback()
    a0 = session.get(Application, application_id)
    if a0 is None or a0.provider_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        a, o = _locked_pair(s, a0.id, a0.opportunity_id)
        if a.status not in (ApplicationStatus.PENDING.value, ApplicationStatus.ACCEPTED.value) or started(o):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=a.status)
        was_accepted = a.status == ApplicationStatus.ACCEPTED.value
        _set_app(s, a, ApplicationStatus.WITHDRAWN.value, "WITHDRAWN", principal.id)
        if was_accepted and o.status == OpportunityStatus.FILLED.value and amman_today() < o.date:  # AC-USVR-02
            _reevaluate(s, o, principal.id, "WITHDRAWAL")
        _notify(s, [o.charity_id], "APPLICATION_WITHDRAWN", o, str(a.id))
        return {"application": application_out(s, a, principal.id)}
