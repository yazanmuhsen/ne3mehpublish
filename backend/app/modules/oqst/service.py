"""Module 2.15 — Organization Quality and Status Tags (docs/contracts/oqst.md, brief C1–C8)."""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal, InvalidOperation
from typing import Any

from sqlalchemy import func, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import REASON_MAX, write_admin_action
from app.core.auth.models import Account, AccountStatus, OrgType, Role
from app.core.clock import amman_today, utcnow
from app.core.db import lock_in_order, new_session, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError, register_error_codes
from app.core.schemas import PAGE_SIZE
from app.core.settings import SINGLE_ROW_ID, PlatformSettings, get_platform_settings
from app.modules import na
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.oqst.models import TagAssignment, TagCode, TagMode, TagReassessmentRun, TagRecommendation, TagRevocation, Tag

log = logging.getLogger("ne3meh.oqst")

register_error_codes({"TAG_CHANGED": 409}, {"TAG_CHANGED": "The tag was changed by someone else."})

ORDER = [TagCode.VERIFIED, TagCode.HIGHLY_RATED, TagCode.PREMIUM, TagCode.TOP_CONTRIBUTOR]  # QUALITY first (FR-OQST-07)

# criteria key → (platform_settings column, minimum, maximum, decimals allowed)
CRITERIA: dict[str, dict[str, tuple[str, int, int, bool]]] = {
    TagCode.VERIFIED: {},
    TagCode.HIGHLY_RATED: {"min_average": ("tag_highly_rated_min_average", 1, 5, True),
                           "min_reviews": ("tag_highly_rated_min_reviews", 1, 1000, False)},
    TagCode.PREMIUM: {"min_average": ("tag_premium_min_average", 1, 5, True), "min_reviews": ("tag_premium_min_reviews", 1, 1000, False),
                      "min_completed": ("tag_premium_min_completed", 1, 1000, False)},
    TagCode.TOP_CONTRIBUTOR: {"top_n": ("top_contributors_n", 1, 50, False)},  # the §2.14 N (C1)
}


def _field(name: str, code: str) -> AppError:
    return AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(name, code)])


# ============================================================================ reads


def tag_ref(t: Tag) -> dict[str, Any]:
    return {"code": t.code, "group": t.tag_group, "name_en": t.name_en, "name_ar": t.name_ar, "icon": t.icon}


def _num(v: Any) -> Any:
    return float(v) if isinstance(v, Decimal) else v


def criteria_of(settings: Any, code: str) -> dict[str, Any]:
    return {k: _num(getattr(settings, col)) for k, (col, *_r) in CRITERIA[code].items()}


def tag_out(t: Tag, settings: Any) -> dict[str, Any]:
    return {**tag_ref(t), "applies_to": list(t.applies_to), "description_en": t.description_en, "description_ar": t.description_ar,
            "mode": t.mode, "criteria": criteria_of(settings, t.code), "version": t.version}


def _tags(session: Session) -> dict[str, Tag]:
    return {t.code: t for t in session.execute(select(Tag)).scalars()}


def list_tags(session: Session) -> dict[str, Any]:
    tags = _tags(session)
    settings = get_platform_settings(session)
    return {"tags": [tag_out(tags[c], settings) for c in ORDER]}


def _revoked(session: Session, account_id: uuid.UUID) -> set[str]:
    return set(session.execute(select(TagRevocation.tag_code).where(TagRevocation.account_id == account_id,
                                                                    TagRevocation.re_enabled_at.is_(None))).scalars())


def _held(session: Session, account_id: uuid.UUID) -> set[str]:
    return set(session.execute(select(TagAssignment.tag_code).where(TagAssignment.account_id == account_id,
                                                                    TagAssignment.removed_at.is_(None))).scalars())


def shown_codes(session: Session, account: Account) -> list[str]:
    """C3: only Approved organizations show tags; Verified is derived unless revoked; the rest are open intervals."""
    if account is None or account.role != Role.ORG.value or account.status != AccountStatus.APPROVED.value:
        return []
    held = _held(session, account.id)
    revoked = _revoked(session, account.id)
    return [c for c in ORDER if (c == TagCode.VERIFIED and c not in revoked) or c in held]


def tags_for(session: Session, account: Account) -> list[dict[str, Any]]:
    """FR-OQST-04/07: TagRef list for profiles, browse, proposals, rankings and the administrator account page."""
    codes = shown_codes(session, account)
    if not codes:
        return []
    tags = _tags(session)
    return [tag_ref(tags[c]) for c in codes]


# ============================================================================ edit a tag (FR-OQST-02)


def _check_criteria(code: str, criteria: dict[str, Any]) -> dict[str, Any]:
    spec = CRITERIA[code]
    for k in criteria:
        if k not in spec:
            raise _field(k, FieldCode.VALUE_OUT_OF_RANGE)
    out: dict[str, Any] = {}
    for k, (_col, lo, hi, decimals) in spec.items():
        v = criteria.get(k)
        if v is None:
            raise _field(k, FieldCode.FIELD_REQUIRED)
        if isinstance(v, bool) or not isinstance(v, (int, float)):
            raise _field(k, FieldCode.VALUE_OUT_OF_RANGE)
        try:
            d = Decimal(str(v))
        except InvalidOperation as e:
            raise _field(k, FieldCode.VALUE_OUT_OF_RANGE) from e
        if not lo <= d <= hi or (decimals and d != d.quantize(Decimal("0.1"))) or (not decimals and d != d.to_integral_value()):
            raise _field(k, FieldCode.VALUE_OUT_OF_RANGE)
        out[k] = d.quantize(Decimal("0.1")) if decimals else int(d)
    return out


def update_tag(session: Session, admin_id: uuid.UUID, code: str, mode: str, criteria: dict[str, Any], expected_version: int) -> dict[str, Any]:
    if code == TagCode.VERIFIED:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=TagMode.DERIVED.value)
    if mode not in (TagMode.AUTOMATIC, TagMode.RECOMMENDED):
        raise _field("mode", FieldCode.INVALID_FORMAT)
    values = _check_criteria(code, criteria)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        settings = lock_in_order(s, [(PlatformSettings, SINGLE_ROW_ID)])[(PlatformSettings, SINGLE_ROW_ID)]
        t = s.execute(select(Tag).where(Tag.code == code).with_for_update()).scalar_one_or_none()
        if t is None:
            raise AppError(ErrorCode.NOT_FOUND)
        if t.version != expected_version:
            raise AppError("TAG_CHANGED", current_version=t.version)
        old = {"mode": t.mode, "criteria": criteria_of(settings, code)}
        changed_settings = {CRITERIA[code][k][0]: v for k, v in values.items() if getattr(settings, CRITERIA[code][k][0]) != v}
        if t.mode == mode and not changed_settings:
            return {"tag": tag_out(t, settings)}  # a no-op edit changes nothing (GR-08)
        for col, v in changed_settings.items():
            setattr(settings, col, v)
        if changed_settings:
            settings.version += 1  # 2.11's settings editor sees the change (SETTINGS_CHANGED)
            settings.updated_at = utcnow()
        t.mode = mode
        t.version += 1
        t.updated_at = utcnow()
        s.flush()
        new = {"mode": t.mode, "criteria": criteria_of(settings, code)}
        write_admin_action(s, admin_id=admin_id, action="TAG_UPDATED", target_type="tag", target_id=None, details={"code": code, "old": old, "new": new})
        return {"tag": tag_out(t, settings)}


# ============================================================================ reassessment (FR-OQST-05/06, C2/C4)


def period_key(schedule: str, today: date) -> str:
    if schedule == "DAILY":
        return today.isoformat()
    if schedule == "WEEKLY":
        y, w, _ = today.isocalendar()
        return f"{y}-W{w:02d}"
    return today.strftime("%Y-%m")


def last_completed_quarter(today: date) -> tuple[date, date]:
    first_this = date(today.year, (today.month - 1) // 3 * 3 + 1, 1)
    end = first_this - timedelta(days=1)
    return date(end.year, (end.month - 1) // 3 * 3 + 1, 1), end


@dataclass
class _Context:
    settings: Any
    tags: dict[str, Tag]
    top: set[uuid.UUID]
    completed: dict[uuid.UUID, int]


def _context(session: Session, today: date) -> _Context:
    from app.modules.ora.service import ranking

    settings = get_platform_settings(session)
    q_from, q_to = last_completed_quarter(today)
    top = {uuid.UUID(str(e["organization"]["id"])) for e in ranking(session, q_from, q_to, limit=settings.top_contributors_n)}
    completed = dict(session.execute(select(DonationMatch.donor_id, func.count(DonationMatch.id))
                                     .where(DonationMatch.status == MatchStatus.COMPLETED.value).group_by(DonationMatch.donor_id)).all())
    return _Context(settings, _tags(session), top, completed)


def _meets(session: Session, ctx: _Context, account: Account, code: str) -> bool:
    from app.modules.orr.service import rating_summary

    if account.org_type not in ctx.tags[code].applies_to:
        return False
    st = ctx.settings
    if code == TagCode.TOP_CONTRIBUTOR:
        return account.id in ctx.top
    rating = rating_summary(session, account.id)  # the displayed average (C2)
    avg = Decimal(str(rating["average"])) if rating else Decimal(0)
    count = rating["count"] if rating else 0
    if code == TagCode.HIGHLY_RATED:
        return avg >= st.tag_highly_rated_min_average and count >= st.tag_highly_rated_min_reviews
    if code == TagCode.PREMIUM:
        return (avg >= st.tag_premium_min_average and count >= st.tag_premium_min_reviews
                and ctx.completed.get(account.id, 0) >= st.tag_premium_min_completed)
    return False


def _supersede(s: Session, account_id: uuid.UUID, code: str, action: str | None = None) -> None:
    q = update(TagRecommendation).where(TagRecommendation.account_id == account_id, TagRecommendation.tag_code == code,
                                        TagRecommendation.status == "PENDING")
    if action is not None:
        q = q.where(TagRecommendation.action == action)
    s.execute(q.values(status="SUPERSEDED"))


def _assign(s: Session, account_id: uuid.UUID, code: str, source: str, run_id: uuid.UUID | None, by: uuid.UUID | None) -> None:
    s.add(TagAssignment(account_id=account_id, tag_code=code, source=source, run_id=run_id, decided_by=by))
    na.notify(s, [account_id], "TAG_ADDED", {"tag_code": code}, ("ACCOUNT", account_id), dedupe_extra=f"{code}:{utcnow().isoformat()}")


def _unassign(s: Session, account_id: uuid.UUID, code: str, reason: str) -> bool:
    n = s.execute(update(TagAssignment).where(TagAssignment.account_id == account_id, TagAssignment.tag_code == code,
                                              TagAssignment.removed_at.is_(None))
                  .values(removed_at=utcnow(), removed_reason=reason)).rowcount
    if n:
        na.notify(s, [account_id], "TAG_REMOVED", {"tag_code": code}, ("ACCOUNT", account_id), dedupe_extra=f"{code}:{utcnow().isoformat()}")
    return bool(n)


def reassess_account(account_id: uuid.UUID, ctx: _Context, run_id: uuid.UUID) -> dict[str, int]:
    """One account, one transaction; idempotent (a resumed run repeats nothing)."""
    counts = {"added": 0, "removed": 0, "recommended": 0}
    with unit_of_work() as uow:
        s = uow.session
        acc = lock_in_order(s, [(Account, account_id)])[(Account, account_id)]
        if acc is None or acc.role != Role.ORG.value or acc.status != AccountStatus.APPROVED.value:  # GR-03: read under the lock
            return counts
        held, revoked = _held(s, acc.id), _revoked(s, acc.id)
        for code in ORDER[1:]:
            tag = ctx.tags[code]
            if acc.org_type not in tag.applies_to or code in revoked:
                continue
            met = _meets(s, ctx, acc, code)
            if tag.mode == TagMode.AUTOMATIC:
                _supersede(s, acc.id, code)
                if met and code not in held:
                    _assign(s, acc.id, code, "AUTOMATIC", run_id, None)
                    counts["added"] += 1
                elif not met and code in held:
                    _unassign(s, acc.id, code, "CRITERIA")
                    counts["removed"] += 1
                continue
            wanted = "ADD" if met and code not in held else ("REMOVE" if not met and code in held else None)
            for other in ("ADD", "REMOVE"):
                if other != wanted:
                    _supersede(s, acc.id, code, other)
            if wanted is not None:
                r = s.execute(insert(TagRecommendation).values(id=uuid.uuid4(), account_id=acc.id, tag_code=code, action=wanted, status="PENDING",
                                                               run_id=run_id, created_at=utcnow())
                              .on_conflict_do_nothing(index_elements=["account_id", "tag_code", "action"],
                                                      index_where=TagRecommendation.status == "PENDING")
                              .returning(TagRecommendation.id)).first()
                counts["recommended"] += r is not None
    return counts


def run_reassessment(key: str | None = None) -> dict[str, Any] | None:
    """C4: the run for the current period (or `key`), once. Returns its counts, or None when it already ran."""
    today = amman_today()
    with new_session() as s:
        settings = get_platform_settings(s)
        key = key or period_key(settings.tag_reassessment_schedule, today)
    now = utcnow()
    with unit_of_work() as uow:  # the worker that inserts the period's row does the work (UNIQUE period_key)
        claimed = uow.session.execute(insert(TagReassessmentRun).values(id=uuid.uuid4(), period_key=key, status="RUNNING", created_at=now)
                                      .on_conflict_do_nothing(index_elements=["period_key"]).returning(TagReassessmentRun.id)).first() is not None
    if not claimed:  # another worker has it; a run left RUNNING for an hour (crash) is taken over, once
        with unit_of_work() as uow:
            claimed = uow.session.execute(update(TagReassessmentRun).where(
                TagReassessmentRun.period_key == key, TagReassessmentRun.status == "RUNNING",
                TagReassessmentRun.created_at < now - timedelta(hours=1)).values(created_at=now)).rowcount
        if not claimed:
            return None
    with new_session() as s:
        run_id = s.execute(select(TagReassessmentRun.id).where(TagReassessmentRun.period_key == key)).scalar_one()
        ctx = _context(s, today)
        ids = list(s.execute(select(Account.id).where(Account.role == Role.ORG.value, Account.status == AccountStatus.APPROVED.value,
                                                      Account.org_type.in_([OrgType.DONATOR.value, OrgType.RECEIVER.value]))
                             .order_by(Account.id)).scalars())
    totals = {"accounts": len(ids), "added": 0, "removed": 0, "recommended": 0}
    for account_id in ids:
        for k, v in reassess_account(account_id, ctx, run_id).items():
            totals[k] += v
    with unit_of_work() as uow:
        uow.session.execute(update(TagReassessmentRun).where(TagReassessmentRun.id == run_id, TagReassessmentRun.status == "RUNNING")
                            .values(status="DONE", finished_at=utcnow(), counts=totals))
    log.info("tag reassessment %s: %s", key, totals)
    return totals


# ============================================================================ recommendations (FR-OQST-03)


def recommendation_out(s: Session, r: TagRecommendation) -> dict[str, Any]:
    a = s.get(Account, r.account_id)
    return {"id": r.id, "tag": tag_ref(s.get(Tag, r.tag_code)), "organization": {"id": a.id, "name": a.name, "org_type": a.org_type},
            "action": r.action, "status": r.status, "created_at": r.created_at}


def list_recommendations(session: Session, page: int) -> dict[str, Any]:
    where = [TagRecommendation.status == "PENDING"]
    total = session.execute(select(func.count(TagRecommendation.id)).where(*where)).scalar_one()
    rows = session.execute(select(TagRecommendation).where(*where).order_by(TagRecommendation.created_at, TagRecommendation.id)
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [recommendation_out(session, r) for r in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def decide(session: Session, admin_id: uuid.UUID, rec_id: uuid.UUID, approve: bool) -> dict[str, Any]:
    session.rollback()
    r0 = session.get(TagRecommendation, rec_id)
    if r0 is None:
        raise AppError(ErrorCode.NOT_FOUND)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        acc = lock_in_order(s, [(Account, r0.account_id)])[(Account, r0.account_id)]
        r = lock_in_order(s, [(TagRecommendation, rec_id)])[(TagRecommendation, rec_id)]
        if r.status != "PENDING":
            raise AppError(ErrorCode.INVALID_STATUS, current_status=r.status)
        if approve and r.action == "ADD":
            if acc.status != AccountStatus.APPROVED.value:
                raise AppError(ErrorCode.INVALID_STATUS, current_status=acc.status)
            if r.tag_code in _revoked(s, acc.id):
                raise AppError(ErrorCode.INVALID_STATUS, current_status="REVOKED")
        n = s.execute(update(TagRecommendation).where(TagRecommendation.id == r.id, TagRecommendation.status == "PENDING")
                      .values(status="APPROVED" if approve else "DISMISSED", decided_by=admin_id, decided_at=utcnow())).rowcount
        if n == 0:  # another administrator decided first
            raise AppError(ErrorCode.INVALID_STATUS, current_status=s.get(TagRecommendation, rec_id, populate_existing=True).status)
        if approve:
            if r.action == "ADD":
                if r.tag_code not in _held(s, acc.id):
                    _assign(s, acc.id, r.tag_code, "APPROVED", None, admin_id)
            else:
                _unassign(s, acc.id, r.tag_code, "APPROVED_REMOVAL")
        write_admin_action(s, admin_id=admin_id, action="TAG_RECOMMENDATION_APPROVED" if approve else "TAG_RECOMMENDATION_DISMISSED",
                           target_type="tag_recommendation", target_id=r.id, details={"code": r.tag_code, "action": r.action,
                                                                                      "account_id": str(acc.id)})
        s.flush()
        s.refresh(r)
        return {"recommendation": recommendation_out(s, r)}


# ============================================================================ revoke / re-enable (FR-OQST-06, D-30)


def _org_and_tag(s: Session, account_id: uuid.UUID, code: str) -> Account:
    acc = lock_in_order(s, [(Account, account_id)])[(Account, account_id)]
    if acc is None or acc.role != Role.ORG.value:
        raise AppError(ErrorCode.NOT_FOUND)
    tag = s.get(Tag, code)
    if tag is None or acc.org_type not in tag.applies_to:
        raise _field("code", FieldCode.VALUE_OUT_OF_RANGE)
    return acc


def revoke(session: Session, admin_id: uuid.UUID, account_id: uuid.UUID, code: str, reason: str | None) -> None:
    text = (reason or "").strip()
    if not text:
        raise _field("reason", "REASON_REQUIRED")
    if len(text) > REASON_MAX:
        raise _field("reason", FieldCode.LENGTH_INVALID)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            s = uow.session
            acc = _org_and_tag(s, account_id, code)
            if code in _revoked(s, acc.id):
                raise AppError(ErrorCode.INVALID_STATUS, current_status="REVOKED")
            shown = code in shown_codes(s, acc)
            s.add(TagRevocation(account_id=acc.id, tag_code=code, reason=text, revoked_by=admin_id))
            if code == TagCode.VERIFIED:
                if shown:
                    na.notify(s, [acc.id], "TAG_REMOVED", {"tag_code": code}, ("ACCOUNT", acc.id), dedupe_extra=f"{code}:{utcnow().isoformat()}")
            else:
                _unassign(s, acc.id, code, "REVOKED")
            _supersede(s, acc.id, code)
            write_admin_action(s, admin_id=admin_id, action="TAG_REVOKED", target_type="account", target_id=acc.id, reason=text,
                               details={"code": code})
    except IntegrityError as e:  # tag_revocation_active_uq: two revocations at the same moment
        raise AppError(ErrorCode.INVALID_STATUS, current_status="REVOKED") from e


def re_enable(session: Session, admin_id: uuid.UUID, account_id: uuid.UUID, code: str) -> None:
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        acc = _org_and_tag(s, account_id, code)
        n = s.execute(update(TagRevocation).where(TagRevocation.account_id == acc.id, TagRevocation.tag_code == code,
                                                  TagRevocation.re_enabled_at.is_(None))
                      .values(re_enabled_at=utcnow(), re_enabled_by=admin_id)).rowcount
        if n == 0:
            raise AppError(ErrorCode.INVALID_STATUS, current_status="ACTIVE")
        if code == TagCode.VERIFIED and code in shown_codes(s, acc):  # derived: shown again at once; others wait (D-30)
            na.notify(s, [acc.id], "TAG_ADDED", {"tag_code": code}, ("ACCOUNT", acc.id), dedupe_extra=f"{code}:{utcnow().isoformat()}")
        write_admin_action(s, admin_id=admin_id, action="TAG_RE_ENABLED", target_type="account", target_id=acc.id, details={"code": code})
