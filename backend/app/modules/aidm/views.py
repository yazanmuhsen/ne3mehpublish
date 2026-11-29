"""Module 2.5 response shapes (docs/contracts/aidm.md)."""

from __future__ import annotations

import uuid
from datetime import datetime
from decimal import Decimal
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.audit import ActorType
from app.core.auth.models import Account
from app.core.clock import utcnow
from app.modules.aidm import internal as I
from app.modules.aidm import scoring as S
from app.modules.aidm import stubs
from app.modules.aidm.models import DonationMatch, MatchStatus, MatchStatusLog
from app.modules.cnm import rules as cnm_rules
from app.modules.cnm.models import Request
from app.modules.cnm.views import request_public_out
from app.modules.dcm.models import Offer
from app.modules.dcm.views import offer_public_out, qty

DONOR, RECEIVER = "DONOR", "RECEIVER"


def side_of(m: DonationMatch, account_id: uuid.UUID) -> str:
    return DONOR if m.donor_id == account_id else RECEIVER


def accepted(m: DonationMatch, side: str) -> bool:
    return (m.donor_accepted_at if side == DONOR else m.receiver_accepted_at) is not None


def _closing(m: DonationMatch, now: datetime) -> dict[str, Any]:
    if not I.is_open(m, now):
        return {"closes_at": None, "closes_because": None, "time_left_seconds": None}
    c = I.closes_at(m)
    return {"closes_at": c, "closes_because": I.closes_because(m), "time_left_seconds": max(0, int((c - now).total_seconds()))}


def summary_out(m: DonationMatch, o: Offer, r: Request, side: str, counterparty: Account, now: datetime | None = None) -> dict[str, Any]:
    t = now or utcnow()
    open_ = I.is_open(m, t)
    return {
        "id": m.id, "status": I.effective_status(m, t), "my_side": side, "needs_my_response": open_ and not accepted(m, side),
        "score": float(m.score), "quantity_fit": m.quantity_fit,
        "offer": {"id": o.id, "item_name": o.item_name, "category": o.category, "quantity": qty(o.quantity), "unit": o.unit},
        "request": {"id": r.id, "item_name": r.item_name, "category": r.category, "remaining_quantity": qty(cnm_rules.remaining(r)),
                    "unit": r.unit, "urgency": r.urgency, "needed_by": r.needed_by},
        "counterparty": {"id": counterparty.id, "name": counterparty.name},
        "expires_at": m.expires_at, **_closing(m, t), "created_at": m.created_at,
    }


def public_org(a: Account) -> dict[str, Any]:
    """PublicOrganization (BR-OVAM-06): never contacts, address, pin or registration number."""
    return {"id": a.id, "name": a.name, "org_type": a.org_type, "kind": a.kind, "description": a.description,
            "logo_url": f"/api/v1/organizations/{a.id}/logo" if a.logo_file_id else None,
            "tags": stubs.organization_tags(a), "rating": stubs.organization_rating(a)}


def components_out(m: DonationMatch) -> dict[str, float]:
    return {"suitability": float(m.comp_s), "quantity": float(m.comp_q), "location": float(m.comp_l),
            "availability": float(m.comp_a), "urgency": float(m.comp_u)}


def weights_out(m: DonationMatch) -> dict[str, int]:
    return {"suitability": m.w_s, "quantity": m.w_q, "location": m.w_l, "availability": m.w_a, "urgency": m.w_u}


def template_params(m: DonationMatch) -> dict[str, Any]:
    comps = (m.comp_s, m.comp_q, m.comp_l, m.comp_a, m.comp_u)
    weights = (m.w_s, m.w_q, m.w_l, m.w_a, m.w_u)
    names = ("suitability", "quantity", "location", "availability", "urgency")
    return {"score": float(m.score), "quantity_fit": m.quantity_fit, "suitability_source": m.suitability_source,
            "points": {n: float(S.q2(Decimal(w) * c)) for n, w, c in zip(names, weights, comps, strict=True)}}


def history_out(session: Session, m: DonationMatch) -> list[dict[str, Any]]:
    logs = session.execute(select(MatchStatusLog).where(MatchStatusLog.match_id == m.id)
                           .order_by(MatchStatusLog.created_at.desc(), MatchStatusLog.id)).scalars().all()
    ids = {x.actor_id for x in logs if x.actor_id is not None}
    names = dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(ids))).all()) if ids else {}
    return [{"event": x.event, "from_status": x.from_status, "to_status": x.to_status, "actor_type": x.actor_type,
             "actor_name": "System" if x.actor_type == ActorType.SYSTEM.value else names.get(x.actor_id, ""),
             "reason": x.reason, "cancel_reason": x.cancel_reason, "at": x.created_at} for x in logs]


def current_fit(o: Offer, r: Request) -> dict[str, str]:
    left = cnm_rules.remaining(r)
    would = min(o.quantity, left) if o.unit == r.unit and left > 0 else Decimal(0)
    return {"remaining_quantity": qty(left), "would_count": qty(would)}


def _location(address: str, lat: float, lon: float) -> dict[str, Any]:
    return {"address_text": address, "latitude": lat, "longitude": lon}


def detail_out(session: Session, m: DonationMatch, side: str, *, admin: bool = False) -> dict[str, Any]:
    now = utcnow()
    o, r = session.get(Offer, m.offer_id), session.get(Request, m.request_id)
    status = I.effective_status(m, now)
    open_ = status in I.OPEN_STATUSES
    counterparty = session.get(Account, m.receiver_id if side == DONOR else m.donor_id)
    revealed = not admin and status in (MatchStatus.CONFIRMED.value, MatchStatus.COMPLETED.value)
    location = None
    if revealed:  # FR-AIDM-07: each other's address and pin once confirmed
        location = (_location(r.address_text, r.latitude, r.longitude) if side == DONOR
                    else _location(o.pickup_address_text, o.pickup_latitude, o.pickup_longitude))
    can_act = not admin and open_ and not accepted(m, side)
    return {
        "id": m.id, "status": status, "my_side": side, "score": float(m.score),
        "components": components_out(m), "weights": weights_out(m), "quantity_fit": m.quantity_fit,
        "suitability_source": m.suitability_source,
        "current_fit": current_fit(o, r),
        "explanation": {"source": m.explanation_source, "text_en": m.explanation_en, "text_ar": m.explanation_ar,
                        "template_params": template_params(m)},
        "approx_distance_km": S.approx_km(m.distance_km),
        "offer": offer_public_out(session, o), "request": request_public_out(session, r),
        "counterparty": public_org(counterparty), "counterparty_location": location,
        "can_accept": can_act, "can_reject": can_act,
        "cancel_reason": I.effective_cancel_reason(m, now), "reject_reason": m.reject_reason,
        "expires_at": m.expires_at, "closes_at": _closing(m, now)["closes_at"], "time_left_seconds": _closing(m, now)["time_left_seconds"],
        "confirmed_at": m.confirmed_at, "counted_quantity": qty(m.counted_quantity),
        "status_history": history_out(session, m), "created_at": m.created_at,
    }


def admin_detail_out(session: Session, m: DonationMatch) -> dict[str, Any]:
    """PFR-AIDM-05: AI reason, S source, stored weights, both addresses and the log; no actions."""
    o, r = session.get(Offer, m.offer_id), session.get(Request, m.request_id)
    donor, receiver = session.get(Account, m.donor_id), session.get(Account, m.receiver_id)
    return {
        "match": detail_out(session, m, DONOR, admin=True),
        "donor": {"id": donor.id, "name": donor.name}, "receiver": {"id": receiver.id, "name": receiver.name},
        "offer_pickup": _location(o.pickup_address_text, o.pickup_latitude, o.pickup_longitude),
        "request_address": _location(r.address_text, r.latitude, r.longitude),
        "ai_reason": m.ai_reason, "suitability_source": m.suitability_source, "explanation_source": m.explanation_source,
        "min_score_used": m.min_score_used, "distance_km": float(m.distance_km),
        "offer_version_used": m.offer_version_used, "request_version_used": m.request_version_used,
        "best_overlap": {"date": m.best_overlap_date, "start_time": m.best_overlap_start.strftime("%H:%M"),
                         "end_time": m.best_overlap_end.strftime("%H:%M"), "minutes": m.best_overlap_minutes},
        "viable_until": m.viable_until, "run_id": m.run_id,
    }
