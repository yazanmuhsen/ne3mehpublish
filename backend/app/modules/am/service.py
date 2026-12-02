"""Module 2.11 — Administrative Management (docs/contracts/am.md, brief C1–C8)."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.audit import ActorType, AdminActionLog, write_admin_action, write_status_log
from app.core.auth.models import Account, AccountStatus, Role
from app.core.clock import utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError
from app.core.schemas import PAGE_SIZE
from app.core.settings import SINGLE_ROW_ID, PlatformSettingLog, PlatformSettings, get_platform_settings
from app.modules import na
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.am.models import ReportNote
from app.modules.cnm.models import Request
from app.modules.dcc.models import Report, ReportStatus, ReportStatusLog
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.itr import compute
from app.modules.oqst.models import TagRecommendation

MAX_TEXT = 1000


def _field(name: str, code: str) -> AppError:
    return AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(name, code)])


def _text(value: str | None, name: str) -> str:
    text = (value or "").strip()
    if not text:
        raise _field(name, FieldCode.FIELD_REQUIRED)
    if len(text) > MAX_TEXT:
        raise _field(name, FieldCode.LENGTH_INVALID)
    return text


# ============================================================================ action log (FR-AM-04)


def action_out(session: Session, a: AdminActionLog) -> dict[str, Any]:
    admin = session.get(Account, a.admin_id)
    return {"id": a.id, "admin_name": admin.name if admin else "", "action": a.action, "target_type": a.target_type, "target_id": a.target_id,
            "reason": a.reason, "created_at": a.created_at}


def action_log(session: Session, admin_id: uuid.UUID | None, action: str | None, target_type: str | None, target_id: uuid.UUID | None,
               date_from: date | None, date_to: date | None, page: int) -> dict[str, Any]:
    if date_from and date_to and date_to < date_from:
        raise _field("to", FieldCode.VALUE_OUT_OF_RANGE)
    where = []
    if admin_id:
        where.append(AdminActionLog.admin_id == admin_id)
    if action:
        where.append(AdminActionLog.action.ilike(f"%{action.strip()}%"))
    if target_type:
        where.append(AdminActionLog.target_type == target_type)
    if target_id:
        where.append(AdminActionLog.target_id == target_id)
    if date_from or date_to:
        start, end = compute.bounds(date_from or date(2000, 1, 1), date_to or date(2999, 12, 31))
        where += [AdminActionLog.created_at >= start, AdminActionLog.created_at < end]
    total = session.execute(select(func.count(AdminActionLog.id)).where(*where)).scalar_one()
    rows = session.execute(select(AdminActionLog).where(*where).order_by(AdminActionLog.created_at.desc(), AdminActionLog.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [action_out(session, a) for a in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


# ============================================================================ dashboard (FR-AM-01)


ACTIVE_OFFER = (OfferStatus.MATCHED.value, OfferStatus.COLLECTED.value, OfferStatus.UNDER_REVIEW.value)


def dashboard(session: Session, admin: Any) -> dict[str, Any]:
    from app.modules.dcc.service import list_donations
    from app.modules.ovam.models import ProfileChangeRequest

    def count(q: Any) -> int:
        return session.execute(q).scalar_one()

    under_review = list_donations(session, admin, "ACTIVE", 1, under_review=True)["items"]
    recent = session.execute(select(AdminActionLog).order_by(AdminActionLog.created_at.desc(), AdminActionLog.id.desc()).limit(20)).scalars()
    return {"dashboard": {
        "pending_registrations": count(select(func.count(Account.id)).where(Account.role == Role.ORG.value,
                                                                            Account.status == AccountStatus.PENDING.value)),
        "pending_change_requests": count(select(func.count(ProfileChangeRequest.id)).where(ProfileChangeRequest.status == "PENDING")),
        "unresolved_reports": count(select(func.count(Report.id)).where(Report.status != ReportStatus.RESOLVED.value)),
        "pending_tag_recommendations": count(select(func.count(TagRecommendation.id)).where(TagRecommendation.status == "PENDING")),
        "active_donations": count(select(func.count(DonationMatch.id)).join(Offer, Offer.id == DonationMatch.offer_id)
                                  .where(DonationMatch.status == MatchStatus.CONFIRMED.value, Offer.status.in_(ACTIVE_OFFER))),
        "under_review_donations": under_review[:20],
        "recent_actions": [action_out(session, a) for a in recent],
    }}


# ============================================================================ monitoring (FR-AM-05)


def monitoring(session: Session, date_from: date | None, date_to: date | None) -> dict[str, Any]:
    date_from, date_to = compute.check_period(date_from, date_to)
    start, end = compute.bounds(date_from, date_to)
    org = Account.role == Role.ORG.value
    active = session.execute(select(func.count(Account.id)).where(org, Account.last_login_at.is_not(None))).scalar_one()
    regs = session.execute(select(Account.category, func.count(Account.id)).where(org, Account.created_at >= start, Account.created_at < end)
                           .group_by(Account.category).order_by(Account.category)).all()
    offers = session.execute(select(func.count(Offer.id)).where(Offer.status != OfferStatus.DRAFT.value, Offer.created_at >= start,
                                                                Offer.created_at < end)).scalar_one()
    requests = session.execute(select(func.count(Request.id)).where(Request.created_at >= start, Request.created_at < end)).scalar_one()
    overview = compute.platform(session, date_from, date_to)  # the 2.10 figures and completion rate (A-09)
    return {"monitoring": {
        "from": date_from, "to": date_to, "accounts_active": active,
        "new_registrations": [{"category": c, "count": n} for c, n in regs],
        "offers_created": offers, "requests_created": requests,
        "donations_confirmed": overview["donations_confirmed"], "donations_completed": overview["donations_completed"],
        "completion_rate": overview["completion_rate"],
    }}


# ============================================================================ report actions (FR-AM-03)


def notes_out(session: Session, report_id: uuid.UUID) -> list[dict[str, Any]]:
    rows = session.execute(select(ReportNote).where(ReportNote.report_id == report_id).order_by(ReportNote.created_at, ReportNote.id)).scalars()
    return [{"id": n.id, "admin_name": session.get(Account, n.admin_id).name, "body": n.body, "created_at": n.created_at} for n in rows]


def _report_out(s: Session, r: Report) -> dict[str, Any]:
    from app.modules.orr.service import problem_report_out

    return {"report": problem_report_out(s, r, history=True)}


def _locked(s: Session, report_id: uuid.UUID) -> Report:
    r = lock_in_order(s, [(Report, report_id)])[(Report, report_id)]
    if r is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return r


def add_note(session: Session, admin_id: uuid.UUID, report_id: uuid.UUID, body: str | None) -> dict[str, Any]:
    text = _text(body, "body")
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        r = _locked(s, report_id)
        s.add(ReportNote(report_id=r.id, admin_id=admin_id, body=text))
        write_admin_action(s, admin_id=admin_id, action="REPORT_NOTE_ADDED", target_type="report", target_id=r.id)
        s.flush()
        return _report_out(s, r)


def investigate(session: Session, admin_id: uuid.UUID, report_id: uuid.UUID) -> dict[str, Any]:
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        r = _locked(s, report_id)
        if r.status != ReportStatus.OPEN.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=r.status)
        r.status, r.updated_at = ReportStatus.UNDER_INVESTIGATION.value, utcnow()
        write_status_log(s, ReportStatusLog, report_id=r.id, from_status=ReportStatus.OPEN.value, to_status=r.status, event="INVESTIGATING",
                         actor_type=ActorType.ADMIN, actor_id=admin_id)
        write_admin_action(s, admin_id=admin_id, action="REPORT_INVESTIGATING", target_type="report", target_id=r.id)
        s.flush()
        return _report_out(s, r)


def _other_party(s: Session, r: Report) -> uuid.UUID | None:
    if r.type == "DONATION":
        m = s.get(DonationMatch, r.match_id)
        return m.receiver_id if r.reporter_id == m.donor_id else m.donor_id
    from app.modules.orr.models import Review

    rv = s.get(Review, r.review_id)
    return rv.reviewer_id if rv is not None else None


def resolve(session: Session, admin_id: uuid.UUID, report_id: uuid.UUID, resolution_text: str | None) -> dict[str, Any]:
    text = _text(resolution_text, "resolution_text")
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        r = _locked(s, report_id)
        if r.status == ReportStatus.RESOLVED.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=r.status)
        old = r.status
        now = utcnow()
        r.status, r.resolution, r.resolved_at, r.updated_at = ReportStatus.RESOLVED.value, text, now, now
        write_status_log(s, ReportStatusLog, report_id=r.id, from_status=old, to_status=r.status, event="RESOLVED", reason=text,
                         actor_type=ActorType.ADMIN, actor_id=admin_id)
        write_admin_action(s, admin_id=admin_id, action="REPORT_RESOLVED", target_type="report", target_id=r.id, reason=text)
        recipients = [x for x in (r.reporter_id, _other_party(s, r)) if x is not None]
        target = ("MATCH", r.match_id) if r.type == "DONATION" else ("REVIEW", r.review_id)
        na.notify(s, list(dict.fromkeys(recipients)), "REPORT_RESOLVED", {"report_id": str(r.id)}, target, dedupe_extra=str(r.id))
        s.flush()
        return _report_out(s, r)


# ============================================================================ settings (Part I §6, brief C6)


# API field → platform_settings column
FIELDS: dict[str, tuple[str, int, int]] = {
    "lockout_minutes": ("login_lockout_minutes", 5, 60),
    "reset_link_minutes": ("password_reset_validity_minutes", 15, 1440),
    "collection_reminder_first_hours": ("collection_reminder_first_hours", 1, 72),
    "collection_reminder_second_hours": ("collection_reminder_second_hours", 1, 72),
    "confirmation_reminder_hours": ("second_confirmation_reminder_hours", 1, 168),
    "under_review_limit_hours": ("under_review_limit_hours", 1, 168),
    "no_confirmation_after_agreed_hours": ("no_confirmation_limit_hours", 24, 720),
    "no_arrangement_limit_hours": ("no_arrangement_limit_hours", 24, 720),
    "under_review_highlight_days": ("under_review_highlight_days", 1, 30),
    "top_contributors_n": ("top_contributors_n", 1, 50),
    "max_active_placements": ("max_active_placements", 1, 20),
}
WEIGHTS: dict[str, str] = {"completed": "ranking_weight_completed", "estimated_kg": "ranking_weight_kg",
                           "consistency": "ranking_weight_consistency", "rating": "ranking_weight_rating"}
SCHEDULES = ("DAILY", "WEEKLY", "MONTHLY")


def settings_out(st: Any) -> dict[str, Any]:
    return {**{k: getattr(st, col) for k, (col, _lo, _hi) in FIELDS.items()},
            "ranking_weights": {k: getattr(st, col) for k, col in WEIGHTS.items()},
            "tag_reassessment_schedule": st.tag_reassessment_schedule, "version": st.version, "updated_at": st.updated_at}


def get_settings(session: Session) -> dict[str, Any]:
    return {"settings": settings_out(get_platform_settings(session))}


def _int(body: dict[str, Any], key: str, name: str, lo: int, hi: int) -> int:
    v = body.get(key)
    if v is None:
        raise _field(name, FieldCode.FIELD_REQUIRED)
    if isinstance(v, bool) or not isinstance(v, int):
        raise _field(name, FieldCode.INVALID_FORMAT)
    if not lo <= v <= hi:
        raise _field(name, FieldCode.VALUE_OUT_OF_RANGE)
    return v


def update_settings(session: Session, admin_id: uuid.UUID, body: dict[str, Any]) -> dict[str, Any]:
    expected = body.get("expected_version")
    if expected is None:
        raise _field("expected_version", FieldCode.FIELD_REQUIRED)
    new: dict[str, Any] = {col: _int(body, k, k, lo, hi) for k, (col, lo, hi) in FIELDS.items()}
    weights = body.get("ranking_weights")
    if not isinstance(weights, dict):
        raise _field("ranking_weights", FieldCode.FIELD_REQUIRED)
    for k, col in WEIGHTS.items():
        new[col] = _int(weights, k, f"ranking_weights.{k}", 0, 100)
    if sum(new[c] for c in WEIGHTS.values()) != 100:
        raise _field("ranking_weights", "WEIGHTS_TOTAL_INVALID")
    if new["under_review_limit_hours"] <= new["second_confirmation_reminder_hours"]:
        raise _field("under_review_limit_hours", FieldCode.VALUE_OUT_OF_RANGE)
    schedule = body.get("tag_reassessment_schedule")
    if schedule not in SCHEDULES:
        raise _field("tag_reassessment_schedule", FieldCode.INVALID_FORMAT)
    new["tag_reassessment_schedule"] = schedule
    names = {col: k for k, (col, _lo, _hi) in FIELDS.items()} | {col: f"ranking_weights.{k}" for k, col in WEIGHTS.items()} | {
        "tag_reassessment_schedule": "tag_reassessment_schedule"}
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        row = lock_in_order(s, [(PlatformSettings, SINGLE_ROW_ID)])[(PlatformSettings, SINGLE_ROW_ID)]
        if row.version != expected:
            raise AppError("SETTINGS_CHANGED", current_version=row.version)
        changes = [(col, getattr(row, col), v) for col, v in new.items() if getattr(row, col) != v]
        if not changes:
            return {"settings": settings_out(row)}  # a no-op (GR-08)
        for col, _old, v in changes:
            setattr(row, col, v)
        row.version += 1
        row.updated_at = utcnow()
        for col, old, v in changes:
            s.add(PlatformSettingLog(settings_version=row.version, field_name=names[col], old_value=old, new_value=v, actor_id=admin_id))
        write_admin_action(s, admin_id=admin_id, action="SETTINGS_CHANGED", target_type="platform_settings", target_id=None,
                           details={"version": row.version, "changes": {names[c]: [o, v] for c, o, v in changes}})
        s.flush()
        return {"settings": settings_out(row)}


def settings_history(session: Session, page: int) -> dict[str, Any]:
    versions = select(PlatformSettingLog.settings_version).distinct().subquery()
    total = session.execute(select(func.count()).select_from(versions)).scalar_one()
    page_versions = session.execute(select(PlatformSettingLog.settings_version).distinct().order_by(PlatformSettingLog.settings_version.desc())
                                    .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars().all()
    items = []
    for v in page_versions:
        logs = session.execute(select(PlatformSettingLog).where(PlatformSettingLog.settings_version == v).order_by(PlatformSettingLog.id)).scalars().all()
        first = min(logs, key=lambda x: x.created_at)
        items.append({"change_id": first.id, "at": first.created_at, "actor_name": session.get(Account, first.actor_id).name, "version_after": v,
                      "changes": [{"field": x.field_name, "old_value": None if x.old_value is None else str(x.old_value),
                                   "new_value": None if x.new_value is None else str(x.new_value)} for x in logs]})
    return {"items": items, "page": page, "page_size": PAGE_SIZE, "total": total}
