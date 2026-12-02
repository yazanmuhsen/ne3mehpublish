"""Module 2.13 — Organization Ratings and Reviews (docs/contracts/orr.md, brief C1–C10)."""

from __future__ import annotations

import uuid
from decimal import ROUND_HALF_UP, Decimal
from typing import Any

from sqlalchemy import exists, func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import REASON_MAX, ActorType, write_admin_action, write_status_log
from app.core.auth.models import Account, Role
from app.core.clock import utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, FieldCode
from app.core.permissions import Principal, lock_account_for_update
from app.core.schemas import PAGE_SIZE
from app.modules import na
from app.modules.dcc.models import Report, ReportStatus, ReportStatusLog
from app.modules.dcc.service import _party_donation
from app.modules.dcm import rules as dcm_rules
from app.modules.dcm.models import FOOD_CATEGORIES, Offer, OfferStatus
from app.modules.orr.models import ALL_RATINGS, DONOR_FIELDS, RECEIVER_FIELDS, Direction, Review, ReviewModerationLog, Visibility
from app.modules.ovam.service import account_is_active

COMMENT_MAX = 500


def _field(field: str, code: str) -> AppError:
    return AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(field, code)])


def _reason(value: str | None) -> str:
    """GR-14: trimmed, not blank, ≤ 500 (the same codes as the other administrator reasons)."""
    text = (value or "").strip()
    if not text:
        raise _field("reason", "REASON_REQUIRED")
    if len(text) > REASON_MAX:
        raise _field("reason", FieldCode.LENGTH_INVALID)
    return text


# ============================================================================ reads


def _org_ref(session: Session, account_id: uuid.UUID) -> dict[str, Any]:
    a = session.get(Account, account_id)
    return {"id": a.id, "name": a.name, "org_type": a.org_type}  # the current name (FR-ORR-06)


def review_out(session: Session, r: Review) -> dict[str, Any]:
    return {
        "id": r.id, "donation_id": r.match_id, "direction": r.direction,
        "reviewer": _org_ref(session, r.reviewer_id), "reviewee": _org_ref(session, r.reviewee_id),
        **{c: getattr(r, c) for c in ALL_RATINGS}, "quantity_matched": r.quantity_matched,
        "comment": r.comment, "visibility": r.visibility, "created_at": r.created_at,
    }


def rating_summary(session: Session, account_id: uuid.UUID) -> dict[str, Any] | None:
    """FR-ORR-05: average of the overall ratings of VISIBLE reviews, one decimal (half up), with the count;
    None = "No ratings yet". Computed at read time, never stored."""
    avg, count = session.execute(
        select(func.avg(Review.overall_rating), func.count(Review.id))
        .where(Review.reviewee_id == account_id, Review.visibility == Visibility.VISIBLE.value)
    ).one()
    if not count:
        return None
    return {"average": float(Decimal(avg).quantize(Decimal("0.1"), rounding=ROUND_HALF_UP)), "count": count}


def may_review(session: Session, match_id: uuid.UUID, offer_status: str, reviewer_id: uuid.UUID) -> bool:
    """C10: `REVIEW` in the donation's allowed_actions."""
    if offer_status != OfferStatus.COMPLETED:
        return False
    return not session.execute(select(exists().where(Review.match_id == match_id, Review.reviewer_id == reviewer_id))).scalar_one()


def _profile_visible(session: Session, principal: Principal, account_id: uuid.UUID) -> Account:
    """C5: administrators see any organization; organizations only what the public profile shows (2.1)."""
    a = session.get(Account, account_id)
    if a is None or a.role != Role.ORG.value:
        raise AppError(ErrorCode.NOT_FOUND)
    if not principal.is_admin and not account_is_active(a):
        raise AppError(ErrorCode.NOT_FOUND)
    return a


def organization_reviews(session: Session, principal: Principal, account_id: uuid.UUID, page: int) -> dict[str, Any]:
    """FR-ORR-05/06: newest first; administrators also get REMOVED reviews."""
    _profile_visible(session, principal, account_id)
    where = [Review.reviewee_id == account_id]
    if not principal.is_admin:
        where.append(Review.visibility == Visibility.VISIBLE.value)
    total = session.execute(select(func.count(Review.id)).where(*where)).scalar_one()
    rows = session.execute(select(Review).where(*where).order_by(Review.created_at.desc(), Review.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [review_out(session, r) for r in rows], "page": page, "page_size": PAGE_SIZE, "total": total,
            "rating": rating_summary(session, account_id)}


# ============================================================================ create (FR-ORR-01…04, 08)


def _check_values(values: dict[str, Any], by_charity: bool, food: bool) -> dict[str, Any]:
    """C2: the ratings of the direction, required integers 1–5; the others refused."""
    allowed = RECEIVER_FIELDS if by_charity else DONOR_FIELDS
    out: dict[str, Any] = {}
    for f in ALL_RATINGS:
        v = values.get(f)
        if f not in allowed or (f == "freshness_rating" and not food):
            if v is not None:
                raise _field(f, FieldCode.VALUE_OUT_OF_RANGE)
            continue
        if v is None:
            raise _field(f, FieldCode.FIELD_REQUIRED)
        if isinstance(v, bool) or not isinstance(v, int) or not 1 <= v <= 5:
            raise _field(f, FieldCode.VALUE_OUT_OF_RANGE)
        out[f] = v
    matched = values.get("quantity_matched")
    if by_charity:
        if matched is None:
            raise _field("quantity_matched", FieldCode.FIELD_REQUIRED)
        out["quantity_matched"] = matched
    elif matched is not None:
        raise _field("quantity_matched", FieldCode.VALUE_OUT_OF_RANGE)
    comment = (values.get("comment") or "").strip()
    if len(comment) > COMMENT_MAX:
        raise _field("comment", FieldCode.LENGTH_INVALID)
    out["comment"] = comment or None
    return out


def _by_crid(session: Session, reviewer_id: uuid.UUID, crid: uuid.UUID) -> Review | None:
    return session.execute(select(Review).where(Review.reviewer_id == reviewer_id, Review.client_request_id == crid)).scalar_one_or_none()


def create_review(session: Session, principal: Principal, match_id: uuid.UUID, crid: uuid.UUID, values: dict[str, Any]) -> tuple[dict[str, Any], bool]:
    session.rollback()
    m0, side = _party_donation(session, principal, match_id)  # 404 for anyone but the two parties (FR-ORR-08)
    again = _by_crid(session, principal.id, crid)
    if again is not None:
        return {"review": review_out(session, again)}, False
    offer = session.get(Offer, m0.offer_id)
    status = dcm_rules.effective_status(offer)
    if status != OfferStatus.COMPLETED:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=status)
    by_charity = principal.id == m0.receiver_id
    checked = _check_values(values, by_charity, offer.category in FOOD_CATEGORIES)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            lock_account_for_update(s, principal.id)
            if s.execute(select(exists().where(Review.match_id == m0.id, Review.reviewer_id == principal.id))).scalar_one():
                raise AppError("ALREADY_EXISTS")
            r = Review(match_id=m0.id, reviewer_id=principal.id, reviewee_id=m0.donor_id if by_charity else m0.receiver_id,
                       client_request_id=crid,
                       direction=(Direction.RECEIVER_REVIEWS_DONOR if by_charity else Direction.DONOR_REVIEWS_RECEIVER).value,
                       visibility=Visibility.VISIBLE.value, **checked)
            s.add(r)
            s.flush()
            return {"review": review_out(s, r)}, True
    except IntegrityError as e:  # two at the same moment: review_party_uq / review_client_request_uq decide (C4)
        session.rollback()
        again = _by_crid(session, principal.id, crid)
        if again is not None:
            return {"review": review_out(session, again)}, False
        raise AppError("ALREADY_EXISTS") from e


# ============================================================================ report a review (FR-ORR-07)


def _report_out(r: Report) -> dict[str, Any]:
    return {"id": r.id, "status": r.status, "created_at": r.created_at}


def report_review(session: Session, principal: Principal, review_id: uuid.UUID, crid: uuid.UUID, reason: str | None) -> tuple[dict[str, Any], bool]:
    session.rollback()
    rv = session.get(Review, review_id)
    if rv is None or rv.visibility != Visibility.VISIBLE.value:
        raise AppError(ErrorCode.NOT_FOUND)
    _profile_visible(session, principal, rv.reviewee_id)
    again = session.execute(select(Report).where(Report.reporter_id == principal.id, Report.client_request_id == crid)).scalar_one_or_none()
    if again is not None:
        return {"report": _report_out(again)}, False
    text = _reason(reason)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            lock_account_for_update(s, principal.id)
            open_mine = exists().where(Report.type == "REVIEW", Report.review_id == rv.id, Report.reporter_id == principal.id,
                                       Report.status != ReportStatus.RESOLVED.value)
            if s.execute(select(open_mine)).scalar_one():
                raise AppError("ALREADY_EXISTS")
            r = Report(type="REVIEW", review_id=rv.id, reporter_id=principal.id, client_request_id=crid, description=text,
                       status=ReportStatus.OPEN.value)
            s.add(r)
            s.flush()
            write_status_log(s, ReportStatusLog, report_id=r.id, from_status=None, to_status=ReportStatus.OPEN.value, event="FILED",
                             actor_type=ActorType.ORGANIZATION, actor_id=principal.id)
            na.notify(s, [principal.id], "REPORT_RECEIVED", {"report_id": str(r.id)}, ("REVIEW", rv.id), dedupe_extra=str(r.id))
            s.flush()
            return {"report": _report_out(r)}, True
    except IntegrityError as e:  # report_open_review_uq decides between two at the same moment
        raise AppError("ALREADY_EXISTS") from e


# ============================================================================ moderation (FR-ORR-09, D-28)


def moderate(session: Session, admin: Principal, review_id: uuid.UUID, action: str, reason: str | None) -> dict[str, Any]:
    """Keep or Remove a reported review: moderation log, its unresolved reports resolved, AdminActionLog,
    REVIEW_DECISION to the reviewer and those reporters — one transaction (SD §6.3)."""
    text = _reason(reason)
    session.rollback()
    if session.get(Review, review_id) is None:
        raise AppError(ErrorCode.NOT_FOUND)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        candidates = s.execute(select(Report.id).where(Report.type == "REVIEW", Report.review_id == review_id,
                                                       Report.status != ReportStatus.RESOLVED.value)).scalars().all()
        # GR-06: the review and its reports are "other rows" — one call locks them by ascending id.
        locked = lock_in_order(s, [(Review, review_id), *((Report, i) for i in candidates)])
        rv = locked[(Review, review_id)]
        reports = {k: v for k, v in locked.items() if k[0] is Report and v.status != ReportStatus.RESOLVED.value}  # re-read under the lock
        if not reports:
            raise AppError("NO_OPEN_REPORT")
        if rv.visibility != Visibility.VISIBLE.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=rv.visibility)
        now = utcnow()
        to = Visibility.REMOVED.value if action == "REMOVE" else Visibility.VISIBLE.value
        s.add(ReviewModerationLog(review_id=rv.id, action=action, from_visibility=rv.visibility, to_visibility=to, reason=text, admin_id=admin.id))
        if to != rv.visibility:
            rv.visibility = to
            rv.updated_at = now
        reporters: list[uuid.UUID] = []
        for rep in reports.values():
            old = rep.status
            rep.status = ReportStatus.RESOLVED.value
            rep.resolution = text
            rep.resolved_at = now
            rep.updated_at = now
            write_status_log(s, ReportStatusLog, report_id=rep.id, from_status=old, to_status=ReportStatus.RESOLVED.value, event="RESOLVED",
                             reason=text, actor_type=ActorType.ADMIN, actor_id=admin.id)
            reporters.append(rep.reporter_id)
        write_admin_action(s, admin_id=admin.id, action="REVIEW_KEPT" if action == "KEEP" else "REVIEW_REMOVED", target_type="review",
                           target_id=rv.id, reason=text)
        recipients = list(dict.fromkeys([rv.reviewer_id, *reporters]))
        na.notify(s, recipients, "REVIEW_DECISION", {"review_id": str(rv.id), "decision": action}, ("REVIEW", rv.id),
                  dedupe_extra=now.isoformat())
        s.flush()
        return {"review": review_out(s, rv)}


# ============================================================================ report queue, read only (FR-AM-02; 2.11 adds the rest)


def _parties(session: Session, r: Report) -> list[dict[str, Any]]:
    if r.type == "REVIEW":
        rv = session.get(Review, r.review_id)
        return [_org_ref(session, rv.reviewer_id), _org_ref(session, rv.reviewee_id)]
    from app.modules.aidm.models import DonationMatch

    m = session.get(DonationMatch, r.match_id)
    return [_org_ref(session, m.donor_id), _org_ref(session, m.receiver_id)]


def problem_report_out(session: Session, r: Report, history: bool = False) -> dict[str, Any]:
    out = {
        "id": r.id, "type": r.type, "status": r.status, "problem_type": r.problem_type, "description": r.description,
        "reporter": _org_ref(session, r.reporter_id), "parties": _parties(session, r),
        "donation_id": r.match_id if r.type == "DONATION" else None, "review_id": r.review_id,
        "resolution_text": r.resolution, "resolved_at": r.resolved_at, "created_at": r.created_at,
    }
    if history:
        from app.modules.am.service import notes_out  # 2.11: internal notes (FR-AM-03)

        out["notes"] = notes_out(session, r.id)
        logs = session.execute(select(ReportStatusLog).where(ReportStatusLog.report_id == r.id)
                               .order_by(ReportStatusLog.created_at, ReportStatusLog.id)).scalars()
        out["status_history"] = [{"event": x.event, "from_status": x.from_status, "to_status": x.to_status, "actor_type": x.actor_type,
                                  "actor_name": session.get(Account, x.actor_id).name if x.actor_id else "System",
                                  "reason": x.reason, "at": x.created_at} for x in logs]
    return out


def list_reports(session: Session, report_type: str | None, status: str | None, page: int) -> dict[str, Any]:
    where = []
    if report_type:
        where.append(Report.type == report_type)
    if status:
        where.append(Report.status == status)
    total = session.execute(select(func.count(Report.id)).where(*where)).scalar_one()
    rows = session.execute(select(Report).where(*where).order_by(Report.created_at.desc(), Report.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [problem_report_out(session, r) for r in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def get_report(session: Session, report_id: uuid.UUID) -> dict[str, Any]:
    r = session.get(Report, report_id)
    if r is None:
        raise AppError(ErrorCode.NOT_FOUND)
    review = session.get(Review, r.review_id) if r.review_id else None
    return {"report": problem_report_out(session, r, history=True), "review": review_out(session, review) if review else None}
