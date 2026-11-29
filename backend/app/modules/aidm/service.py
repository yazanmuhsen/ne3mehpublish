"""Module 2.5 endpoint logic (docs/contracts/aidm.md). GR-02 steps 1–4 run in the router's `access(...)`;
ownership (NOT_FOUND) and target state (INVALID_STATUS) are checked here."""

from __future__ import annotations

import uuid
from typing import Any

from sqlalchemy import and_, case, func, or_, select
from sqlalchemy.orm import Session, aliased

from app.core.audit import ActorType, write_admin_action
from app.core.auth.models import Account, AccountStatus
from app.core.clock import amman_date_of, utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.core.settings import MatchingSettings, MatchingSettingLog
from app.modules import na
from app.modules.aidm import internal as I
from app.modules.aidm import scoring as S
from app.modules.aidm import stubs, views
from app.modules.aidm.models import CancelReason, DonationMatch, MatchEvent, MatchStatus, RunKind
from app.modules.cnm import ledger
from app.modules.cnm import rules as cnm_rules
from app.modules.cnm.models import Request, RequestStatus
from app.modules.dcm import rules as dcm_rules
from app.modules.dcm import transitions as T
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.dcm.views import offer_public_out, qty

register_error_codes(
    {"ALREADY_RESPONDED": 409, "COUNTERPARTY_UNAVAILABLE": 409, "OFFER_UNAVAILABLE": 409, "SETTINGS_CHANGED": 409},
    {"ALREADY_RESPONDED": "You have already responded.", "COUNTERPARTY_UNAVAILABLE": "The other organization is not available.",
     "OFFER_UNAVAILABLE": "The offer is no longer available.", "SETTINGS_CHANGED": "The settings were changed."},
)

REASON_MAX = 500


def _page(total: int, items: list[dict[str, Any]], page: int) -> dict[str, Any]:
    return {"items": items, "page": page, "page_size": PAGE_SIZE, "total": total}


Counterparty = aliased(Account)


def _summaries(session: Session, base: Any, order: list[Any], page: int, me: uuid.UUID | None) -> dict[str, Any]:
    """Rows of (match, offer, request, counterparty) → MatchSummary page. me=None: administrator view."""
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(*order).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).all()
    now = utcnow()
    items = []
    for m, o, r, other in rows:
        side = views.side_of(m, me) if me is not None else views.DONOR
        items.append(views.summary_out(m, o, r, side, other, now))
    return _page(total, items, page)


def _base(me: uuid.UUID | None) -> Any:
    counterparty_id = case((DonationMatch.donor_id == me, DonationMatch.receiver_id), else_=DonationMatch.donor_id) if me else DonationMatch.receiver_id
    return (select(DonationMatch, Offer, Request, Counterparty)
            .join(Offer, Offer.id == DonationMatch.offer_id)
            .join(Request, Request.id == DonationMatch.request_id)
            .join(Counterparty, Counterparty.id == counterparty_id))


# ============================================================================ lists (PFR-AIDM-02)

FILTERS = ("NEEDS_RESPONSE", "WAITING", "CONFIRMED", "CLOSED")


def inbox(session: Session, principal: Principal, filt: str, page: int) -> dict[str, Any]:
    """C9: NEEDS_RESPONSE (soonest closing first), WAITING, CONFIRMED, CLOSED (newest first)."""
    me = principal.id
    now = utcnow()
    mine = or_(DonationMatch.donor_id == me, DonationMatch.receiver_id == me)
    my_accept = case((DonationMatch.donor_id == me, DonationMatch.donor_accepted_at), else_=DonationMatch.receiver_accepted_at)
    open_ = I.open_clause(now)
    closing = func.least(DonationMatch.expires_at, DonationMatch.viable_until)
    newest = [DonationMatch.created_at.desc(), DonationMatch.id.desc()]
    if filt == "NEEDS_RESPONSE":
        where, order = and_(open_, my_accept.is_(None)), [closing, DonationMatch.id]
    elif filt == "WAITING":
        where, order = and_(open_, my_accept.is_not(None)), newest
    elif filt == "CONFIRMED":
        where, order = DonationMatch.status.in_([MatchStatus.CONFIRMED.value, MatchStatus.COMPLETED.value]), newest
    else:
        where, order = or_(DonationMatch.status.in_([MatchStatus.REJECTED.value, MatchStatus.EXPIRED.value, MatchStatus.CANCELLED.value]),
                           and_(DonationMatch.status.in_(I.OPEN_STATUSES), ~open_)), newest
    return _summaries(session, _base(me).where(mine, where), order, page, me)


def for_offer(session: Session, principal: Principal, offer_id: uuid.UUID, page: int) -> dict[str, Any]:
    """FR-AIDM-03 ranking per offer: score, earlier needed-by (none last), earlier request, id."""
    o = session.get(Offer, offer_id)
    if o is None or o.owner_id != principal.id or o.status == OfferStatus.DRAFT:
        raise AppError(ErrorCode.NOT_FOUND)
    order = [DonationMatch.score.desc(), Request.needed_by.asc().nulls_last(), Request.created_at, Request.id]
    return _summaries(session, _base(principal.id).where(DonationMatch.offer_id == offer_id), order, page, principal.id)


def for_request(session: Session, principal: Principal, request_id: uuid.UUID, page: int) -> dict[str, Any]:
    """FR-AIDM-03 ranking per request: score, earlier offer, id."""
    r = session.get(Request, request_id)
    if r is None or r.owner_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    order = [DonationMatch.score.desc(), Offer.created_at, Offer.id]
    return _summaries(session, _base(principal.id).where(DonationMatch.request_id == request_id), order, page, principal.id)


def _party_match(session: Session, principal: Principal, match_id: uuid.UUID) -> DonationMatch:
    m = I.read_match_for_parties(session, match_id, principal.id)
    if m is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return m


def detail(session: Session, principal: Principal, match_id: uuid.UUID) -> dict[str, Any]:
    m = _party_match(session, principal, match_id)
    return {"match": views.detail_out(session, m, views.side_of(m, principal.id))}


# ============================================================================ accept / reject (FR-AIDM-06/07)


def _notify(session: Session, recipients: list[I.Recipient]) -> None:
    for r in recipients:
        na.notify(session, [r.account_id], r.event, r.params, r.target)


def accept(session: Session, principal: Principal, match_id: uuid.UUID) -> dict[str, Any]:
    """First acceptance → DONOR_/RECEIVER_ACCEPTED (reserves nothing). Second → ONE transaction (lock
    offer → request → match): T5, I2 from current values, CONFIRMED, competitors cancelled, TR7.
    Any failure rolls everything back (AC-AIDM-119)."""
    me = principal.id
    session.rollback()
    found = _party_match(session, principal, match_id)
    offer_id, request_id = found.offer_id, found.request_id
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, me)  # GR-03: still Approved
        now = utcnow()
        # Competing open proposals are locked together with this one, in ascending id order (GR-06).
        competing = s.execute(select(DonationMatch.id).where(
            or_(DonationMatch.offer_id == offer_id, DonationMatch.request_id == request_id),
            DonationMatch.status.in_(I.OPEN_STATUSES), DonationMatch.id != match_id)).scalars().all()
        locked = lock_in_order(s, [(Offer, offer_id), (Request, request_id), (DonationMatch, match_id),
                                   *[(DonationMatch, c) for c in competing]])
        o, r, m = locked[(Offer, offer_id)], locked[(Request, request_id)], locked[(DonationMatch, match_id)]
        side = views.side_of(m, me)
        status = I.effective_status(m, now)
        if status not in I.OPEN_STATUSES:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
        if views.accepted(m, side):
            raise AppError("ALREADY_RESPONDED")
        other = s.get(Account, m.receiver_id if side == views.DONOR else m.donor_id, populate_existing=True)
        if other is None or other.status != AccountStatus.APPROVED.value:
            raise AppError("COUNTERPARTY_UNAVAILABLE")
        today = amman_date_of(now)
        if dcm_rules.effective_status(o, today) != OfferStatus.AVAILABLE:
            raise AppError("OFFER_UNAVAILABLE", current_status=dcm_rules.effective_status(o, today))
        if cnm_rules.effective_status(r, today) != RequestStatus.OPEN or cnm_rules.remaining(r) <= 0:
            raise AppError("REQUEST_UNAVAILABLE", current_status=cnm_rules.effective_status(r, today))
        mine = {"donor_accepted_at": now} if side == views.DONOR else {"receiver_accepted_at": now}
        other_accepted = views.accepted(m, views.RECEIVER if side == views.DONOR else views.DONOR)

        if not other_accepted:
            to = MatchStatus.DONOR_ACCEPTED if side == views.DONOR else MatchStatus.RECEIVER_ACCEPTED
            if not I.move(s, m, to, MatchEvent(to.value), ActorType.ORGANIZATION, me, **mine):
                raise AppError(ErrorCode.INVALID_STATUS, current_status=I.effective_status(m))
            na.notify(s, [other.id], "MATCH_ACCEPTED_BY_OTHER", {}, ("MATCH", m.id))
            s.flush()
            return {"match": views.detail_out(s, m, side), "confirmed": False}

        # ---- second acceptance (FR-AIDM-07) ----
        if not T.mark_matched(s, o.id, me):  # T5
            raise AppError("OFFER_UNAVAILABLE", current_status=dcm_rules.effective_status(o))
        result = ledger.apply_confirmed_match(s, r.id, m.id, o.id, o.quantity, o.unit, actor_id=me)  # I2, current values
        if not I.move(s, m, MatchStatus.CONFIRMED, MatchEvent.CONFIRMED, ActorType.ORGANIZATION, me,
                      confirmed_at=now, counted_quantity=result.counted, **mine):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=I.effective_status(m))
        cancelled = 0
        for c_id in competing:
            c = locked[(DonationMatch, c_id)]
            if c is None or not I.is_open(c, now):
                continue
            if c.offer_id == o.id:
                reason = CancelReason.COMPETING_OFFER_MATCHED
            elif result.fully_covered:
                reason = CancelReason.REQUEST_FULLY_COVERED
            else:
                continue  # a partly covered request keeps its other proposals
            if I.move(s, c, MatchStatus.CANCELLED, MatchEvent.CANCELLED, ActorType.SYSTEM, None, cancel=reason):
                cancelled += 1
                for a in (c.donor_id, c.receiver_id):
                    na.notify(s, [a], "MATCH_CANCELLED_COMPETING", {"reason": reason.value}, ("MATCH", c.id))
        if result.remaining > 0:
            I.request_matching(s, RunKind.REQUEST, r.id)  # TR7
        stubs.on_match_confirmed(s, m.id)
        na.notify(s, [m.donor_id, m.receiver_id], "MATCH_CONFIRMED", {}, ("MATCH", m.id))
        s.flush()
        return {"match": views.detail_out(s, m, side), "confirmed": True, "counted_quantity": qty(result.counted),
                "remaining_quantity": qty(result.remaining), "request_status": result.request_status,
                "cancelled_competing_count": cancelled}


def reject(session: Session, principal: Principal, match_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    """Only a party that has not accepted; optional reason ≤ 500 shown to the other; blocks the pair."""
    text = (reason or "").strip() or None
    if text is not None and len(text) > REASON_MAX:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "LENGTH_INVALID")])
    me = principal.id
    session.rollback()
    _party_match(session, principal, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, me)
        m = I.lock_match(s, match_id)
        side = views.side_of(m, me)
        status = I.effective_status(m)
        if status not in I.OPEN_STATUSES:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
        if views.accepted(m, side):
            raise AppError("ALREADY_RESPONDED")
        if not I.move(s, m, MatchStatus.REJECTED, MatchEvent.REJECTED, ActorType.ORGANIZATION, me, reason=text, reject_reason=text):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=I.effective_status(m))
        other = m.receiver_id if side == views.DONOR else m.donor_id
        na.notify(s, [other], "MATCH_REJECTED", {"reason": text}, ("MATCH", m.id))
        s.flush()
        return {"match": views.detail_out(s, m, side)}


# ============================================================================ browse (PFR-AIDM-03)


def _my_match(session: Session, me: uuid.UUID, offer_id: uuid.UUID) -> uuid.UUID | None:
    return session.execute(select(DonationMatch.id).where(DonationMatch.offer_id == offer_id, DonationMatch.receiver_id == me)
                           .order_by(DonationMatch.created_at.desc()).limit(1)).scalar_one_or_none()


def _km(viewer: Account, o: Offer) -> int | None:
    if viewer.latitude is None or viewer.longitude is None:
        return None
    return S.approx_km(S.haversine_km(viewer.latitude, viewer.longitude, o.pickup_latitude, o.pickup_longitude))


def browse(session: Session, principal: Principal, category: str | None, page: int) -> dict[str, Any]:
    today = amman_date_of(utcnow())
    viewer = session.get(Account, principal.id)
    donor = aliased(Account)  # active_offer_clause correlates its own Account subquery
    base = select(Offer, donor).join(donor, donor.id == Offer.owner_id).where(dcm_rules.active_offer_clause(today))
    if category:
        base = base.where(Offer.category == category)
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(Offer.created_at.desc(), Offer.id.desc()).offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).all()
    items = [{
        "id": o.id, "item_name": o.item_name, "category": o.category, "quantity": qty(o.quantity), "unit": o.unit,
        "expiry_date": o.expiry_date, "availability_end": o.availability_end, "approx_distance_km": _km(viewer, o),
        "donor": {"id": d.id, "name": d.name, "tags": stubs.organization_tags(d), "rating": stubs.organization_rating(d)},
        "has_proposal_with_me": _my_match(session, principal.id, o.id) is not None, "created_at": o.created_at,
    } for o, d in rows]
    return {**_page(total, items, page), "featured": stubs.featured_placements(session)}


def browse_offer(session: Session, principal: Principal, offer_id: uuid.UUID) -> dict[str, Any]:
    today = amman_date_of(utcnow())
    o = session.get(Offer, offer_id)
    donor = session.get(Account, o.owner_id) if o is not None else None
    if o is None or donor is None or not dcm_rules.is_matchable(o, donor, today):
        raise AppError(ErrorCode.NOT_FOUND)
    viewer = session.get(Account, principal.id)
    return {"offer": offer_public_out(session, o, today), "donor": views.public_org(donor), "approx_distance_km": _km(viewer, o),
            "my_match_id": _my_match(session, principal.id, o.id)}


# ============================================================================ settings (PFR-AIDM-04)

RANGES = {"near_distance_km": (1, 100), "max_distance_km": (2, 200), "min_handoff_minutes": (5, 240), "min_score": (1, 100),
          "response_window_hours": (1, 168)}
COLUMNS = {"weights.suitability": "weight_s", "weights.quantity": "weight_q", "weights.location": "weight_l",
           "weights.availability": "weight_a", "weights.urgency": "weight_u", "near_distance_km": "near_distance_km",
           "max_distance_km": "max_distance_km", "min_handoff_minutes": "min_handoff_overlap_minutes", "min_score": "min_match_score",
           "response_window_hours": "proposal_response_hours"}


def settings_out(row: MatchingSettings) -> dict[str, Any]:
    return {"weights": {"suitability": row.weight_s, "quantity": row.weight_q, "location": row.weight_l,
                        "availability": row.weight_a, "urgency": row.weight_u},
            "near_distance_km": row.near_distance_km, "max_distance_km": row.max_distance_km,
            "min_handoff_minutes": row.min_handoff_overlap_minutes, "min_score": row.min_match_score,
            "response_window_hours": row.proposal_response_hours, "version": row.version, "updated_at": row.updated_at}


def get_settings(session: Session) -> dict[str, Any]:
    return {"settings": settings_out(session.get(MatchingSettings, 1, populate_existing=True))}


def check_settings(values: dict[str, int]) -> None:
    fields: list[FieldError] = []
    for k, v in values.items():
        lo, hi = (0, 100) if k.startswith("weights.") else RANGES[k]
        if not lo <= v <= hi:
            fields.append(FieldError(k, "VALUE_OUT_OF_RANGE"))
    weights_ok = not any(f.field.startswith("weights.") for f in fields)
    if weights_ok and sum(v for k, v in values.items() if k.startswith("weights.")) != 100:
        fields.append(FieldError("weights", "WEIGHTS_TOTAL_INVALID"))
    distances_ok = not any(f.field.endswith("distance_km") for f in fields)
    if distances_ok and values["near_distance_km"] >= values["max_distance_km"]:
        fields.append(FieldError("near_distance_km", "DISTANCE_ORDER_INVALID"))
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)


def put_settings(session: Session, admin: Principal, values: dict[str, int], expected_version: int) -> dict[str, Any]:
    """Version-checked; each changed field logged (old, new); one AdminActionLog; no change → nothing."""
    check_settings(values)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        row = lock_in_order(s, [(MatchingSettings, 1)])[(MatchingSettings, 1)]
        if row.version != expected_version:
            raise AppError("SETTINGS_CHANGED", current_version=row.version)
        changes = [(k, getattr(row, col), values[k]) for k, col in COLUMNS.items() if getattr(row, col) != values[k]]
        if not changes:
            return {"settings": settings_out(row)}
        for k, _old, new in changes:
            setattr(row, COLUMNS[k], new)
        row.version += 1
        row.updated_at = utcnow()
        for k, old, new in changes:
            s.add(MatchingSettingLog(settings_version=row.version, field_name=k, old_value=old, new_value=new, actor_id=admin.id))
        write_admin_action(s, admin_id=admin.id, action="MATCHING_SETTINGS_CHANGED", target_type="matching_settings", target_id=None,
                           details={"version": row.version, "changes": {k: [old, new] for k, old, new in changes}})
        s.flush()
        return {"settings": settings_out(row)}


def settings_history(session: Session, page: int) -> dict[str, Any]:
    versions = select(MatchingSettingLog.settings_version).distinct().subquery()
    total = session.execute(select(func.count()).select_from(versions)).scalar_one()
    page_versions = session.execute(select(MatchingSettingLog.settings_version).distinct()
                                    .order_by(MatchingSettingLog.settings_version.desc())
                                    .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars().all()
    items = []
    for v in page_versions:
        logs = session.execute(select(MatchingSettingLog, Account.name).join(Account, Account.id == MatchingSettingLog.actor_id)
                               .where(MatchingSettingLog.settings_version == v).order_by(MatchingSettingLog.id)).all()
        first = min(logs, key=lambda x: x[0].created_at)[0]
        items.append({"change_id": first.id, "at": first.created_at, "actor_name": logs[0][1], "version_after": v,
                      "changes": [{"field": x.field_name, "old_value": None if x.old_value is None else str(x.old_value),
                                   "new_value": None if x.new_value is None else str(x.new_value)} for x, _ in logs]})
    return _page(total, items, page)


# ============================================================================ administrators (PFR-AIDM-05)


def admin_list(session: Session, status: str | None, account_id: uuid.UUID | None, offer_id: uuid.UUID | None,
               request_id: uuid.UUID | None, page: int) -> dict[str, Any]:
    now = utcnow()
    base = _base(None)
    if status:
        if status in I.OPEN_STATUSES:
            base = base.where(DonationMatch.status == status, I.open_clause(now))
        elif status == MatchStatus.EXPIRED.value:
            base = base.where(or_(DonationMatch.status == status, and_(DonationMatch.status.in_(I.OPEN_STATUSES),
                                  DonationMatch.expires_at <= now, DonationMatch.expires_at <= DonationMatch.viable_until)))
        elif status == MatchStatus.CANCELLED.value:
            base = base.where(or_(DonationMatch.status == status, and_(DonationMatch.status.in_(I.OPEN_STATUSES),
                                  DonationMatch.viable_until <= now, DonationMatch.viable_until < DonationMatch.expires_at)))
        else:
            base = base.where(DonationMatch.status == status)
    if account_id:
        base = base.where(or_(DonationMatch.donor_id == account_id, DonationMatch.receiver_id == account_id))
    if offer_id:
        base = base.where(DonationMatch.offer_id == offer_id)
    if request_id:
        base = base.where(DonationMatch.request_id == request_id)
    return _summaries(session, base, [DonationMatch.created_at.desc(), DonationMatch.id.desc()], page, None)


def admin_detail(session: Session, match_id: uuid.UUID) -> dict[str, Any]:
    m = session.get(DonationMatch, match_id)
    if m is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return views.admin_detail_out(session, m)

