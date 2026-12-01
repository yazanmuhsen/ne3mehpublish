"""Module 2.14 — Organization Recognition and Advertising (docs/contracts/ora.md, brief C1–C8)."""

from __future__ import annotations

import uuid
from collections import defaultdict
from dataclasses import dataclass, field
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal
from typing import Any

from sqlalchemy import case, func, select
from sqlalchemy.orm import Session

from app.core.audit import write_admin_action
from app.core.auth.models import Account, AccountStatus, OrgType, Role
from app.core.clock import amman_date_of, amman_today, utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError, register_error_codes
from app.core.schemas import PAGE_SIZE
from app.core.settings import SINGLE_ROW_ID, PlatformSettings, get_platform_settings
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.dcm.models import Offer
from app.modules.itr.compute import Factors, bounds
from app.modules.itr.models import FactorKind
from app.modules.ora.models import Placement, PlacementLabel
from app.modules.orr.service import rating_summary
from app.modules.ovam.service import public_profile
from app.modules.thc.models import DonationOutcome, HandoffConfirmation, Outcome

register_error_codes({"PLACEMENT_CHANGED": 409, "LIMIT_REACHED": 409},
                     {"PLACEMENT_CHANGED": "The placement was changed by someone else.",
                      "LIMIT_REACHED": "The maximum number of active placements is reached."})

PERIODS = ("MONTH", "QUARTER", "YEAR", "CUSTOM")


def _field(name: str, code: str) -> AppError:
    return AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(name, code)])


def _num(v: Decimal, places: str = "0.01") -> float:
    return float(v.quantize(Decimal(places), rounding=ROUND_HALF_UP))


# ============================================================================ periods (C1)


def period_range(period: str, date_from: date | None, date_to: date | None, today: date | None = None) -> tuple[date, date]:
    today = today or amman_today()
    if period not in PERIODS:
        raise _field("period", FieldCode.INVALID_FORMAT)
    anchor = date_from or today
    if period == "MONTH":
        start = anchor.replace(day=1)
        end = (start.replace(day=28) + timedelta(days=4)).replace(day=1) - timedelta(days=1)
    elif period == "QUARTER":
        start = date(anchor.year, (anchor.month - 1) // 3 * 3 + 1, 1)
        nxt = date(start.year + (start.month + 3 > 12), (start.month + 2) % 12 + 1, 1)
        end = nxt - timedelta(days=1)
    elif period == "YEAR":
        start, end = date(anchor.year, 1, 1), date(anchor.year, 12, 31)
    else:
        missing = [FieldError(n, FieldCode.FIELD_REQUIRED) for n, v in (("from", date_from), ("to", date_to)) if v is None]
        if missing:
            raise AppError(ErrorCode.VALIDATION_ERROR, fields=missing)
        start, end = date_from, date_to  # type: ignore[assignment]
        if end < start:
            raise _field("to", FieldCode.VALUE_OUT_OF_RANGE)
    return start, min(end, today)  # weeks still to come never count against consistency


# ============================================================================ ranking (FR-ORA-01/02/08)


@dataclass
class _Donor:
    account: Account
    completed: int = 0
    kg: Decimal = Decimal(0)
    totals: dict[tuple[str, str], Decimal] = field(default_factory=lambda: defaultdict(Decimal))
    charities: set[uuid.UUID] = field(default_factory=set)
    weeks: set[int] = field(default_factory=set)


def ranking(session: Session, date_from: date, date_to: date, limit: int | None = None) -> list[dict[str, Any]]:
    """Approved Donators with ≥ 1 completed donation in the period (C3), scored per D-29 and ordered with the ties of FR-ORA-08.
    Placements are never read here (FR-ORA-07)."""
    settings = get_platform_settings(session)
    start, end = bounds(date_from, date_to)
    rows = session.execute(
        select(DonationMatch, Offer, DonationOutcome, Account)
        .join(Offer, Offer.id == DonationMatch.offer_id)
        .join(DonationOutcome, DonationOutcome.match_id == DonationMatch.id)
        .join(Account, Account.id == DonationMatch.donor_id)
        .where(DonationMatch.status == MatchStatus.COMPLETED.value, DonationOutcome.outcome == Outcome.COMPLETED.value,
               DonationOutcome.created_at >= start, DonationOutcome.created_at < end,
               Account.role == Role.ORG.value, Account.org_type == OrgType.DONATOR.value,
               Account.status == AccountStatus.APPROVED.value)
    ).all()
    factors = Factors(session)
    donors: dict[uuid.UUID, _Donor] = {}
    for m, o, outcome, acc in rows:
        d = donors.setdefault(acc.id, _Donor(acc))
        received = session.execute(select(HandoffConfirmation.received_quantity).where(
            HandoffConfirmation.match_id == m.id, HandoffConfirmation.answer == "RECEIVED")).scalar_one_or_none()
        qty = Decimal(received if received is not None else o.quantity)  # D-42
        day = amman_date_of(outcome.created_at)
        d.completed += 1
        d.totals[(o.unit, o.category)] += qty
        d.charities.add(m.receiver_id)
        d.weeks.add((day - date_from).days // 7)
        if o.unit == "KG":
            d.kg += qty
        elif o.unit in ("PIECES", "BOXES"):  # §2.10 conversion; litres excluded (D-29)
            conv = factors.on(FactorKind.AVG_KG_PER_PIECE if o.unit == "PIECES" else FactorKind.AVG_KG_PER_BOX, o.category, day)
            if conv is not None:
                d.kg += qty * conv.value
    if not donors:
        return []
    weeks_in_period = ((date_to - date_from).days // 7) + 1
    max_completed = max(d.completed for d in donors.values())
    max_kg = max(d.kg for d in donors.values())
    wc, wk, wn, wr = (settings.ranking_weight_completed, settings.ranking_weight_kg, settings.ranking_weight_consistency,
                      settings.ranking_weight_rating)
    scored = []
    for d in donors.values():
        rating = rating_summary(session, d.account.id)
        avg = Decimal(str(rating["average"])) if rating else None
        consistency = Decimal(len(d.weeks)) / Decimal(weeks_in_period)
        score = (wc * Decimal(d.completed) / Decimal(max_completed)
                 + wk * (d.kg / max_kg if max_kg > 0 else Decimal(0))
                 + wn * consistency
                 + wr * ((avg or Decimal(0)) / Decimal(5)))  # weights total 100 → a 0–100 score
        scored.append((score, d, consistency, avg))
    scored.sort(key=lambda t: (-t[0], -t[1].completed, t[1].account.created_at, str(t[1].account.id)))
    n = limit if limit is not None else settings.top_contributors_n
    out = []
    for rank, (score, d, consistency, avg) in enumerate(scored[:n], start=1):
        out.append({
            "rank": rank, "organization": public_profile(session, d.account.id), "score": _num(score),
            "completed_donations": d.completed, "estimated_kg": _num(d.kg), "consistency": _num(consistency, "0.0001"),
            "average_rating": float(avg) if avg is not None else None,
            "totals_per_unit": [{"unit": u, "category": c, "quantity": _num(q), "label": "VERIFIED"} for (u, c), q in sorted(d.totals.items())],
            "distinct_charities": len(d.charities),
        })
    return out


def top_contributors(session: Session, period: str, date_from: date | None, date_to: date | None) -> dict[str, Any]:
    start, end = period_range(period, date_from, date_to)
    return {"from": start, "to": end, "entries": ranking(session, start, end)}


def suggestions(session: Session) -> dict[str, Any]:
    """FR-ORA-09: the last completed calendar month (Amman)."""
    first_this_month = amman_today().replace(day=1)
    end = first_this_month - timedelta(days=1)
    return {"entries": ranking(session, end.replace(day=1), end)}


# ============================================================================ placements (FR-ORA-03/04/06/07)


def _state(p: Placement, today: date) -> str:
    if p.removed_at is not None:
        return "REMOVED"
    if p.end_date < today:
        return "ENDED"
    return "ACTIVE" if p.start_date <= today else "SCHEDULED"


def placement_out(session: Session, p: Placement, today: date | None = None) -> dict[str, Any]:
    today = today or amman_today()
    a = session.get(Account, p.organization_id)
    return {"id": p.id, "organization": {"id": a.id, "name": a.name, "org_type": a.org_type}, "label": p.label,
            "start_date": p.start_date, "end_date": p.end_date, "active_today": _state(p, today) == "ACTIVE",
            "version": p.version, "created_at": p.created_at}


def active_placements(session: Session) -> list[dict[str, Any]]:
    """C6 / GR-09: active today, organization Approved now (restricted organizations hidden); FEATURED first."""
    today = amman_today()
    rows = session.execute(
        select(Placement).join(Account, Account.id == Placement.organization_id)
        .where(Placement.removed_at.is_(None), Placement.start_date <= today, Placement.end_date >= today,
               Account.status == AccountStatus.APPROVED.value)
        .order_by(case((Placement.label == PlacementLabel.FEATURED.value, 0), else_=1), Placement.start_date, Placement.id)
    ).scalars()
    return [placement_out(session, p, today) for p in rows]


def list_placements(session: Session, include_ended: bool, page: int) -> dict[str, Any]:
    where = [Placement.removed_at.is_(None)]
    if not include_ended:
        where.append(Placement.end_date >= amman_today())
    total = session.execute(select(func.count(Placement.id)).where(*where)).scalar_one()
    rows = session.execute(select(Placement).where(*where).order_by(Placement.created_at.desc(), Placement.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [placement_out(session, p) for p in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def _check_dates(start: date | None, end: date | None, today: date, start_changed: bool) -> tuple[date, date]:
    missing = [FieldError(n, FieldCode.FIELD_REQUIRED) for n, v in (("start_date", start), ("end_date", end)) if v is None]
    if missing:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=missing)
    if start_changed and start < today:  # type: ignore[operator]
        raise _field("start_date", FieldCode.VALUE_OUT_OF_RANGE)
    if end < start:  # type: ignore[operator]
        raise _field("end_date", FieldCode.VALUE_OUT_OF_RANGE)
    return start, end  # type: ignore[return-value]


def _check_label(org: Account, label: str) -> None:
    """SD §7.8 (v2.2): FEATURED needs a Donator; SPONSORED any Approved organization."""
    if label == PlacementLabel.FEATURED.value and org.org_type != OrgType.DONATOR.value:
        raise _field("organization_id", FieldCode.VALUE_OUT_OF_RANGE)


def _check_cap(s: Session, start: date, end: date, cap: int, except_id: uuid.UUID | None = None) -> None:
    """C5: on every day of the range, fewer than `cap` other placements (not removed) may cover it. Runs under the settings lock."""
    q = select(Placement.start_date, Placement.end_date).where(Placement.removed_at.is_(None), Placement.start_date <= end,
                                                               Placement.end_date >= start)
    if except_id is not None:
        q = q.where(Placement.id != except_id)
    others = s.execute(q).all()
    day = start
    while day <= end:
        if sum(1 for a, b in others if a <= day <= b) >= cap:
            raise AppError("LIMIT_REACHED")
        day += timedelta(days=1)


def _values(p: Placement) -> dict[str, Any]:
    return {"label": p.label, "start_date": p.start_date.isoformat(), "end_date": p.end_date.isoformat()}


def create_placement(session: Session, admin_id: uuid.UUID, organization_id: uuid.UUID | None, label: str, start: date | None,
                     end: date | None) -> dict[str, Any]:
    if organization_id is None:
        raise _field("organization_id", FieldCode.FIELD_REQUIRED)
    today = amman_today()
    start, end = _check_dates(start, end, today, start_changed=True)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        org = lock_in_order(s, [(Account, organization_id)])[(Account, organization_id)]  # the status is read under the lock (GR-03)
        if org is None or org.role != Role.ORG.value:
            raise AppError(ErrorCode.NOT_FOUND)
        if org.status != AccountStatus.APPROVED.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=org.status)
        _check_label(org, label)
        settings = lock_in_order(s, [(PlatformSettings, SINGLE_ROW_ID)])[(PlatformSettings, SINGLE_ROW_ID)]  # SD §6.5
        _check_cap(s, start, end, settings.max_active_placements)
        p = Placement(organization_id=org.id, label=label, start_date=start, end_date=end, version=1, created_by=admin_id)
        s.add(p)
        s.flush()
        write_admin_action(s, admin_id=admin_id, action="PLACEMENT_CREATED", target_type="placement", target_id=p.id,
                           details={"organization_id": str(org.id), **_values(p)})
        return {"placement": placement_out(s, p, today)}


def _editable(s: Session, placement_id: uuid.UUID, today: date) -> tuple[Placement, PlatformSettings]:
    locked = lock_in_order(s, [(PlatformSettings, SINGLE_ROW_ID), (Placement, placement_id)])
    p = locked[(Placement, placement_id)]
    if p is None:
        raise AppError(ErrorCode.NOT_FOUND)
    state = _state(p, today)
    if state in ("ENDED", "REMOVED"):
        raise AppError(ErrorCode.INVALID_STATUS, current_status=state)
    return p, locked[(PlatformSettings, SINGLE_ROW_ID)]


def update_placement(session: Session, admin_id: uuid.UUID, placement_id: uuid.UUID, label: str, start: date | None, end: date | None,
                     expected_version: int | None) -> dict[str, Any]:
    if expected_version is None:
        raise _field("expected_version", FieldCode.FIELD_REQUIRED)
    today = amman_today()
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        p, settings = _editable(s, placement_id, today)
        if p.version != expected_version:
            raise AppError("PLACEMENT_CHANGED", current_version=p.version)
        if (label, start, end) == (p.label, p.start_date, p.end_date):
            return {"placement": placement_out(s, p, today)}  # a no-op edit changes nothing (GR-08)
        start, end = _check_dates(start, end, today, start_changed=start != p.start_date)
        org = s.get(Account, p.organization_id)
        if org.status != AccountStatus.APPROVED.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=org.status)
        _check_label(org, label)
        _check_cap(s, start, end, settings.max_active_placements, except_id=p.id)
        old = _values(p)
        p.label, p.start_date, p.end_date = label, start, end
        p.version += 1
        p.updated_at = utcnow()
        write_admin_action(s, admin_id=admin_id, action="PLACEMENT_UPDATED", target_type="placement", target_id=p.id,
                           details={"old": old, "new": _values(p)})
        return {"placement": placement_out(s, p, today)}


def remove_placement(session: Session, admin_id: uuid.UUID, placement_id: uuid.UUID) -> None:
    today = amman_today()
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        p, _ = _editable(s, placement_id, today)
        p.removed_at = utcnow()
        p.removed_by = admin_id
        p.version += 1
        p.updated_at = p.removed_at
        write_admin_action(s, admin_id=admin_id, action="PLACEMENT_REMOVED", target_type="placement", target_id=p.id, details=_values(p))

