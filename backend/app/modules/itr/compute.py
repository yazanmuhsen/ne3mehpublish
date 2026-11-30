"""Impact figures (FR-ITR-01…03, 05, 06; brief C2–C6). Pure reads; the backend computes every number.

A completed donation counts with the charity's received quantity, else the offer quantity (D-42). Verified totals
are grouped by unit and category and never summed across units. Estimates use the factor in effect on each
donation's completion date and carry the formula and the factors used (D-15).
"""

from __future__ import annotations

import uuid
from collections import defaultdict
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from decimal import ROUND_HALF_UP, Decimal
from typing import Any

from sqlalchemy import and_, func, or_, select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, Role
from app.core.clock import amman_date_of, amman_to_utc, utcnow
from app.core.errors import AppError, ErrorCode, FieldError
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.cnm.models import Request, RequestStatus
from app.modules.dcm import rules as dcm_rules
from app.modules.dcm.models import Offer
from app.modules.itr.models import FactorKind, ImpactFactor
from app.modules.thc.models import DonationOutcome, HandoffConfirmation, Outcome

FOOD = ("COOKED_FOOD", "PACKAGED_FOOD", "FRESH_PRODUCE")
TWO = Decimal("0.01")


def q2(v: Decimal) -> Decimal:
    return Decimal(v).quantize(TWO, rounding=ROUND_HALF_UP)


def s(v: Decimal) -> str:
    return str(q2(v))


def check_period(date_from: date | None, date_to: date | None) -> tuple[date, date]:
    fields = [FieldError(n, "FIELD_REQUIRED") for n, v in (("from", date_from), ("to", date_to)) if v is None]
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)
    if date_to < date_from:  # type: ignore[operator]
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("to", "VALUE_OUT_OF_RANGE")])
    return date_from, date_to  # type: ignore[return-value]


def bounds(date_from: date, date_to: date) -> tuple[datetime, datetime]:
    """Asia/Amman calendar dates, inclusive, as a UTC half-open interval (GR-05)."""
    return amman_to_utc(date_from, time(0, 0)), amman_to_utc(date_to + timedelta(days=1), time(0, 0))


# ---- factors --------------------------------------------------------------------------------------------


class Factors:
    """All factor versions, looked up by kind + category on a date (the latest effective on or before it)."""

    def __init__(self, session: Session) -> None:
        self.rows = list(session.execute(select(ImpactFactor).order_by(ImpactFactor.effective_date.desc(),
                                                                         ImpactFactor.created_at.desc())).scalars())

    def on(self, kind: FactorKind, category: str | None, day: date) -> ImpactFactor | None:
        for f in self.rows:
            if f.kind == kind and f.category == category and f.effective_date <= day:
                return f
        return None


def factor_out(f: ImpactFactor) -> dict[str, Any]:
    return {"factor_id": str(f.id), "kind": f.kind, "value": str(f.value.normalize()), "unit": f.unit, "source": f.source,
            "effective_date": f.effective_date.isoformat()}


# ---- completed donations ---------------------------------------------------------------------------------


@dataclass(frozen=True)
class Completed:
    match_id: uuid.UUID
    category: str
    unit: str
    quantity: Decimal  # received, else offered (D-42)
    day: date  # Asia/Amman completion date


def completed_in(session: Session, date_from: date, date_to: date, account_id: uuid.UUID | None) -> list[Completed]:
    """FR-ITR-01/06: only COMPLETED donations whose outcome falls in the period."""
    start, end = bounds(date_from, date_to)
    q = (select(DonationMatch, Offer, DonationOutcome)
         .join(Offer, Offer.id == DonationMatch.offer_id)
         .join(DonationOutcome, DonationOutcome.match_id == DonationMatch.id)
         .where(DonationMatch.status == MatchStatus.COMPLETED.value, DonationOutcome.outcome == Outcome.COMPLETED.value,
                DonationOutcome.created_at >= start, DonationOutcome.created_at < end))
    if account_id is not None:
        q = q.where(or_(DonationMatch.donor_id == account_id, DonationMatch.receiver_id == account_id))
    out = []
    for m, o, outcome in session.execute(q).all():
        received = session.execute(select(HandoffConfirmation.received_quantity).where(
            HandoffConfirmation.match_id == m.id, HandoffConfirmation.answer == "RECEIVED")).scalar_one_or_none()
        out.append(Completed(m.id, o.category, o.unit, Decimal(received if received is not None else o.quantity),
                             amman_date_of(outcome.created_at)))
    return out


def verified_totals(items: list[Completed]) -> list[dict[str, Any]]:
    """Per unit and category; never summed across units (FR-ITR-01)."""
    totals: dict[tuple[str, str], Decimal] = defaultdict(Decimal)
    for c in items:
        totals[(c.unit, c.category)] += c.quantity
    return [{"unit": u, "category": cat, "quantity": s(v), "label": "VERIFIED"} for (u, cat), v in sorted(totals.items())]


def estimates(items: list[Completed], factors: Factors) -> list[dict[str, Any]]:
    """FR-ITR-05: meals, waste and CO₂ avoided, estimated kg — only where the factors exist (brief C4)."""
    meals, meal_factors = Decimal(0), {}
    est_kg: dict[str, Decimal] = defaultdict(Decimal)
    est_kg_factors: dict[str, dict[str, Any]] = defaultdict(dict)
    per: dict[tuple[str, str], Decimal] = defaultdict(Decimal)  # (metric, category) → value
    per_factors: dict[tuple[str, str], dict[str, Any]] = defaultdict(dict)
    for c in items:
        kg: Decimal | None = None
        conv = None
        if c.unit == "KG":
            kg = c.quantity
        elif c.unit in ("PIECES", "BOXES"):  # litres are never converted
            conv = factors.on(FactorKind.AVG_KG_PER_PIECE if c.unit == "PIECES" else FactorKind.AVG_KG_PER_BOX, c.category, c.day)
            if conv is not None:
                kg = c.quantity * conv.value
                est_kg[c.category] += kg
                est_kg_factors[c.category][str(conv.id)] = factor_out(conv)
        if kg is None or c.category not in FOOD:
            continue
        per_meal = factors.on(FactorKind.KG_PER_MEAL, None, c.day)
        if per_meal is not None:
            meals += kg / per_meal.value
            meal_factors[str(per_meal.id)] = factor_out(per_meal)
            if conv is not None:
                meal_factors[str(conv.id)] = factor_out(conv)
        for metric, kind in (("FOOD_WASTE_AVOIDED", FactorKind.WASTE_AVOIDED_PER_KG), ("CO2_AVOIDED", FactorKind.CO2_AVOIDED_PER_KG)):
            f = factors.on(kind, c.category, c.day)
            if f is not None:
                per[(metric, c.category)] += kg * f.value
                per_factors[(metric, c.category)][str(f.id)] = factor_out(f)
                if conv is not None:
                    per_factors[(metric, c.category)][str(conv.id)] = factor_out(conv)
    out: list[dict[str, Any]] = []
    if meal_factors:
        out.append({"metric": "MEALS", "category": None, "value": s(meals), "unit": "meals", "label": "ESTIMATED",
                    "formula": "food kg ÷ kg per meal", "factors": list(meal_factors.values())})
    for (metric, cat), v in sorted(per.items()):
        out.append({"metric": metric, "category": cat, "value": s(v), "unit": "kg CO₂" if metric == "CO2_AVOIDED" else "kg",
                    "label": "ESTIMATED", "formula": f"food kg × {'waste' if metric == 'FOOD_WASTE_AVOIDED' else 'CO₂'} factor for the category",
                    "factors": list(per_factors[(metric, cat)].values())})
    for cat, v in sorted(est_kg.items()):
        out.append({"metric": "ESTIMATED_KG", "category": cat, "value": s(v), "unit": "kg", "label": "ESTIMATED",
                    "formula": "pieces or boxes × average kg for the category", "factors": list(est_kg_factors[cat].values())})
    return out


def factors_used(figures: dict[str, Any]) -> list[dict[str, Any]]:
    seen: dict[str, dict[str, Any]] = {}
    for e in figures.get("estimates", []):
        for f in e["factors"]:
            seen[f["factor_id"]] = f
    return list(seen.values())


# ---- the two views --------------------------------------------------------------------------------------


def _count(session: Session, q: Any) -> int:
    return session.execute(select(func.count()).select_from(q.subquery())).scalar_one()


def organization(session: Session, account_id: uuid.UUID, date_from: date, date_to: date) -> dict[str, Any]:
    """FR-ITR-02: donations confirmed, completed and cancelled in the period, and totals per unit."""
    start, end = bounds(date_from, date_to)
    mine = or_(DonationMatch.donor_id == account_id, DonationMatch.receiver_id == account_id)
    confirmed = _count(session, select(DonationMatch.id).where(mine, DonationMatch.confirmed_at >= start, DonationMatch.confirmed_at < end))
    outcomes = select(DonationOutcome.outcome).join(DonationMatch, DonationMatch.id == DonationOutcome.match_id).where(
        mine, DonationOutcome.created_at >= start, DonationOutcome.created_at < end)
    rows = session.execute(outcomes).scalars().all()
    items = completed_in(session, date_from, date_to, account_id)
    figures = {"from": date_from.isoformat(), "to": date_to.isoformat(), "donations_confirmed": confirmed,
               "donations_completed": sum(1 for r in rows if r == Outcome.COMPLETED),
               "donations_cancelled": sum(1 for r in rows if r in (Outcome.CANCELLED, Outcome.FAILED_COLLECTION)),
               "verified_totals": verified_totals(items), "estimates": estimates(items, Factors(session))}
    return figures


def platform(session: Session, date_from: date, date_to: date) -> dict[str, Any]:
    """FR-ITR-03: accounts by type and status, available offers, active requests, completion rate (A-09)."""
    start, end = bounds(date_from, date_to)
    today = amman_date_of(utcnow())
    accounts = session.execute(select(Account.org_type, Account.status, func.count()).where(Account.role == Role.ORG.value)
                               .group_by(Account.org_type, Account.status).order_by(Account.org_type, Account.status)).all()
    available = _count(session, select(Offer.id).where(dcm_rules.active_offer_clause(today)))
    active_requests = _count(session, select(Request.id).where(or_(
        and_(Request.status == RequestStatus.OPEN.value, Request.open_until >= today), Request.status == RequestStatus.MATCHED.value)))
    in_period = select(DonationMatch.status).where(DonationMatch.confirmed_at >= start, DonationMatch.confirmed_at < end)
    statuses = session.execute(in_period).scalars().all()
    completed_of_confirmed = sum(1 for x in statuses if x == MatchStatus.COMPLETED)
    items = completed_in(session, date_from, date_to, None)
    return {
        "from": date_from.isoformat(), "to": date_to.isoformat(),
        "accounts_by_type_and_status": [{"org_type": t, "status": st, "count": n} for t, st, n in accounts],
        "available_offers": available, "active_requests": active_requests,
        "donations_confirmed": len(statuses), "donations_completed": len(items),
        "completion_rate": None if not statuses else float((Decimal(completed_of_confirmed) / Decimal(len(statuses))).quantize(Decimal("0.0001"))),
        "verified_totals": verified_totals(items), "estimates": estimates(items, Factors(session)),
    }

