"""Module 2.7 logic (docs/contracts/thc.md): confirmations, Under Review, administrator actions, outcomes.

Every offer status change goes through the 2.2 transitions (T8, T10–T14); match and ledger updates go
through 2.5's P4/P5 (CR-084). Lock order (GR-06): account → offer → request → match → progress.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta
from decimal import Decimal, InvalidOperation
from typing import Any

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_admin_action
from app.core.auth.models import Account, AccountStatus, Role
from app.core.clock import amman_to_utc, utcnow
from app.core.db import lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes
from app.core.permissions import Principal, lock_account_for_update
from app.core.settings import get_platform_settings
from app.modules import na
from app.modules.aidm import internal as I
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.cnm.models import Request
from app.modules.dcc import service as dcc
from app.modules.dcc.models import Arrangement, Side
from app.modules.dcm import transitions as T
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.dcm.views import qty
from app.modules.thc.models import Answer, DonationOutcome, DonationProgress, HandoffConfirmation, Outcome, Route

register_error_codes({"NO_OPEN_REPORT": 409}, {"NO_OPEN_REPORT": "There is no open report on this donation."})

REASON_MAX = 500
EXTEND = timedelta(hours=48)  # D-24


# ============================================================================ helpers


def ensure_progress(session: Session, match_id: uuid.UUID) -> DonationProgress:
    """The donation's progress row (created at confirmation; lazily for older donations), locked. It keeps a copy of the
    handoff timer settings in force at creation (2.11 C7: settings apply to records created afterwards)."""
    cfg = get_platform_settings(session)
    session.execute(insert(DonationProgress).values(
        match_id=match_id, updated_at=utcnow(), cfg_reminder_first_hours=cfg.collection_reminder_first_hours,
        cfg_reminder_second_hours=cfg.collection_reminder_second_hours, cfg_confirmation_reminder_hours=cfg.second_confirmation_reminder_hours,
        cfg_under_review_limit_hours=cfg.under_review_limit_hours, cfg_no_confirmation_hours=cfg.no_confirmation_limit_hours,
        cfg_no_arrangement_hours=cfg.no_arrangement_limit_hours).on_conflict_do_nothing())
    return session.execute(select(DonationProgress).where(DonationProgress.match_id == match_id)
                           .with_for_update(key_share=True).execution_options(populate_existing=True)).scalar_one()


def timer_settings(p: DonationProgress, cfg: Any) -> dict[str, int]:
    """The donation's copied timer settings, else the current ones (donations confirmed before 2.11)."""
    def pick(copy: int | None, current: int) -> int:
        return copy if copy is not None else current

    return {
        "reminder_first": pick(p.cfg_reminder_first_hours, cfg.collection_reminder_first_hours),
        "reminder_second": pick(p.cfg_reminder_second_hours, cfg.collection_reminder_second_hours),
        "confirmation_reminder": pick(p.cfg_confirmation_reminder_hours, cfg.second_confirmation_reminder_hours),
        "under_review_limit": pick(p.cfg_under_review_limit_hours, cfg.under_review_limit_hours),
        "no_confirmation": pick(p.cfg_no_confirmation_hours, cfg.no_confirmation_limit_hours),
        "no_arrangement": pick(p.cfg_no_arrangement_hours, cfg.no_arrangement_limit_hours),
    }


def record_outcome(session: Session, match_id: uuid.UUID, outcome: Outcome, reason: str | None, actor_type: ActorType,
                   actor_id: uuid.UUID | None) -> None:
    """FR-THC-05: one outcome per donation (a second one is ignored)."""
    session.execute(insert(DonationOutcome).values(match_id=match_id, outcome=outcome.value, reason=reason, actor_type=actor_type.value,
                                                   actor_id=None if actor_type == ActorType.SYSTEM else actor_id, created_at=utcnow())
                    .on_conflict_do_nothing())


def confirmations_of(session: Session, match_id: uuid.UUID) -> dict[str, HandoffConfirmation]:
    rows = session.execute(select(HandoffConfirmation).where(HandoffConfirmation.match_id == match_id)).scalars()
    return {c.side: c for c in rows}


def agreed_instant(a: Arrangement | None) -> datetime | None:
    """The last agreed date + start time as a UTC instant (C-06: it stays in force while a change is pending)."""
    if a is None or a.agreed_at is None:
        return None
    return amman_to_utc(a.agreed_date, a.agreed_time)


def _admins(session: Session) -> list[uuid.UUID]:
    return list(session.execute(select(Account.id).where(Account.role == Role.ADMIN.value,
                                                         Account.status == AccountStatus.APPROVED.value)).scalars())


def _both(session: Session, m: DonationMatch, event: str, params: dict[str, Any] | None = None, extra: str | None = None) -> None:
    na.notify(session, [m.donor_id, m.receiver_id], event, params or {}, ("MATCH", m.id), dedupe_extra=extra)


def to_under_review(session: Session, m: DonationMatch, route: Route, actor_type: ActorType, actor_id: uuid.UUID | None,
                    reason: str | None = None) -> None:
    """T10 (Matched) / T12 (Collected) → Under Review; the episode starts; parties and administrators told."""
    T.mark_under_review(session, m.offer_id, actor_type, actor_id, reason)
    p = ensure_progress(session, m.id)
    now = utcnow()
    p.under_review_since, p.under_review_route, p.updated_at = now, route.value, now
    session.flush()
    params = {"route": route.value}
    _both(session, m, "DONATION_UNDER_REVIEW", params, extra=now.isoformat())
    na.notify(session, _admins(session), "DONATION_UNDER_REVIEW", params, ("MATCH", m.id), dedupe_extra=now.isoformat())


def _complete(session: Session, m: DonationMatch, actor_type: ActorType, actor_id: uuid.UUID | None, *, by_charity: uuid.UUID | None,
              reason: str | None = None) -> None:
    """T11 (Collected, the charity's receipt) or T13 (Under Review, SYSTEM / ADMIN) + P5 + outcome COMPLETED."""
    offer = session.get(Offer, m.offer_id)
    if offer.status == OfferStatus.UNDER_REVIEW:
        T.mark_completed(session, m.offer_id, actor_type, actor_id if actor_type != ActorType.SYSTEM else None, reason)
    else:
        T.mark_completed(session, m.offer_id, ActorType.ORGANIZATION, by_charity)
    I.complete_confirmed_match(session, m.offer_id, actor_type, actor_id if actor_type != ActorType.SYSTEM else None)
    record_outcome(session, m.id, Outcome.COMPLETED, reason, actor_type, actor_id)


def _lock_donation(s: Session, m0: DonationMatch) -> tuple[Offer, Request, DonationMatch]:
    rows = lock_in_order(s, [(Offer, m0.offer_id), (Request, m0.request_id), (DonationMatch, m0.id)])
    return rows[(Offer, m0.offer_id)], rows[(Request, m0.request_id)], rows[(DonationMatch, m0.id)]


def _reason(value: str | None) -> str:
    text = (value or "").strip()
    if not text:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "REASON_REQUIRED")])
    if len(text) > REASON_MAX:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("reason", "LENGTH_INVALID")])
    return text


# ============================================================================ confirmations (FR-THC-04/06)


def may_confirm(session: Session, m: DonationMatch, offer: Offer, side: str) -> bool:
    """C3: CONFIRMED match; Matched/Collected with an arrangement agreed at least once, or Under Review; once per side."""
    if m.status != MatchStatus.CONFIRMED or side in confirmations_of(session, m.id):
        return False
    if offer.status == OfferStatus.UNDER_REVIEW:
        return True
    a = session.get(Arrangement, m.id)
    return offer.status in (OfferStatus.MATCHED, OfferStatus.COLLECTED) and a is not None and a.agreed_at is not None


def _check_answer(offer: Offer, side: str, answer: str, quantity: Any, note: str | None, reason: str | None) -> tuple[Decimal | None, str | None, str | None]:
    allowed = (Answer.HANDED_OVER, Answer.DID_NOT_HAPPEN) if side == Side.DONOR else (Answer.RECEIVED, Answer.DID_NOT_HAPPEN)
    if answer not in {a.value for a in allowed}:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("answer", "INVALID_FORMAT")])
    fields: list[FieldError] = []
    received: Decimal | None = None
    text_note = (note or "").strip() or None
    text_reason = (reason or "").strip() or None
    if text_note is not None and len(text_note) > REASON_MAX:
        fields.append(FieldError("note", "LENGTH_INVALID"))
    if answer == Answer.RECEIVED:
        try:
            received = None if quantity is None or str(quantity).strip() == "" else Decimal(str(quantity).strip())
        except InvalidOperation:
            received = Decimal("NaN")
        if received is None:
            fields.append(FieldError("received_quantity", "FIELD_REQUIRED"))
        elif not received.is_finite() or received.as_tuple().exponent < -2 or (  # type: ignore[operator]
                offer.unit in ("PIECES", "BOXES") and received != received.to_integral_value()):
            fields.append(FieldError("received_quantity", "INVALID_FORMAT"))
        elif received <= 0 or received > offer.quantity:
            fields.append(FieldError("received_quantity", "VALUE_OUT_OF_RANGE"))
        elif received != offer.quantity and text_note is None:
            fields.append(FieldError("note", "FIELD_REQUIRED"))  # a note is required when it differs
    if answer == Answer.DID_NOT_HAPPEN:
        if text_reason is None:
            fields.append(FieldError("reason", "REASON_REQUIRED"))
        elif len(text_reason) > REASON_MAX:
            fields.append(FieldError("reason", "LENGTH_INVALID"))
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)
    return received, text_note, text_reason if answer == Answer.DID_NOT_HAPPEN else None


def confirm(session: Session, principal: Principal, match_id: uuid.UUID, answer: str, quantity: Any, note: str | None,
            reason: str | None) -> dict[str, Any]:
    session.rollback()
    m0, side = dcc._party_donation(session, principal, match_id)
    offer0 = session.get(Offer, m0.offer_id)
    received, text_note, text_reason = _check_answer(offer0, side, answer, quantity, note, reason)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        lock_account_for_update(s, principal.id)
        offer, _r, m = _lock_donation(s, m0)
        if side in confirmations_of(s, m.id):
            raise AppError("ALREADY_RESPONDED")
        if not may_confirm(s, m, offer, side):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=offer.status)
        p = ensure_progress(s, m.id)
        now = utcnow()
        s.add(HandoffConfirmation(match_id=m.id, side=side, answer=answer, received_quantity=received, note=text_note, reason=text_reason,
                                  actor_id=principal.id))
        s.flush()
        if p.first_confirmation_at is None:
            limit = timer_settings(p, get_platform_settings(s))["under_review_limit"]
            p.first_confirmation_at, p.review_deadline_at = now, now + timedelta(hours=limit)
        p.updated_at = now
        answers = {c.side: c.answer for c in confirmations_of(s, m.id).values()}
        negative = Answer.DID_NOT_HAPPEN in answers.values()
        positive = any(a != Answer.DID_NOT_HAPPEN for a in answers.values())
        charity_id = m.receiver_id
        if offer.status == OfferStatus.UNDER_REVIEW:
            if not negative and len(answers) == 2:  # the missing positive answer, no conflict → T13 SYSTEM
                _complete(s, m, ActorType.SYSTEM, None, by_charity=None)
                _both(s, m, "DONATION_COMPLETED")
        elif negative:
            to_under_review(s, m, Route.CONFLICT if positive else Route.DID_NOT_HAPPEN, ActorType.SYSTEM, None)
        else:
            if answer == Answer.HANDED_OVER:
                T.mark_collected(s, offer.id, principal.id)  # T8
            if answers.get(Side.DONOR) == Answer.HANDED_OVER and answers.get(Side.RECEIVER) == Answer.RECEIVED:
                _complete(s, m, ActorType.ORGANIZATION, principal.id, by_charity=charity_id)  # T11 + P5 (AC-THC-01)
                _both(s, m, "DONATION_COMPLETED")
        s.flush()
        return {"donation": dcc.donation_out(s, s.get(DonationMatch, m.id), principal)}


# ============================================================================ administrator actions (FR-THC-06, D-24, D-25)


def _admin_donation(session: Session, admin: Principal, match_id: uuid.UUID) -> DonationMatch:
    return dcc._donation(session, admin, match_id)


def _admin_out(s: Session, admin: Principal, m: DonationMatch) -> dict[str, Any]:
    return {"donation": dcc.donation_out(s, s.get(DonationMatch, m.id), admin)}


def admin_under_review(session: Session, admin: Principal, match_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    text = _reason(reason)
    session.rollback()
    m0 = _admin_donation(session, admin, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        offer, _r, m = _lock_donation(s, m0)
        if offer.status not in (OfferStatus.MATCHED, OfferStatus.COLLECTED) or m.status != MatchStatus.CONFIRMED:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=offer.status)
        if not dcc.unresolved_report_exists(s, m.id):
            raise AppError("NO_OPEN_REPORT")
        to_under_review(s, m, Route.ADMIN_REPORT, ActorType.ADMIN, admin.id, text)
        write_admin_action(s, admin_id=admin.id, action="DONATION_UNDER_REVIEW", target_type="donation_match", target_id=m.id, reason=text)
        s.flush()
        return _admin_out(s, admin, m)


def _under_review_locked(s: Session, m0: DonationMatch) -> tuple[Offer, DonationMatch]:
    offer, _r, m = _lock_donation(s, m0)
    if offer.status != OfferStatus.UNDER_REVIEW or m.status != MatchStatus.CONFIRMED:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=offer.status)
    return offer, m


def admin_extend(session: Session, admin: Principal, match_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    text = _reason(reason)
    session.rollback()
    m0 = _admin_donation(session, admin, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        _offer, m = _under_review_locked(s, m0)
        p = ensure_progress(s, m.id)
        now = utcnow()
        p.review_deadline_at, p.updated_at = now + EXTEND, now  # informational; status stays Under Review (D-24)
        answered = confirmations_of(s, m.id)
        for side, account_id in ((Side.DONOR.value, m.donor_id), (Side.RECEIVER.value, m.receiver_id)):
            if side not in answered:
                na.notify(s, [account_id], "CONFIRMATION_REMINDER", {}, ("MATCH", m.id), dedupe_extra=now.isoformat())
        _both(s, m, "DONATION_EXTENDED", {"review_deadline_at": p.review_deadline_at.isoformat()}, extra=now.isoformat())
        write_admin_action(s, admin_id=admin.id, action="DONATION_EXTENDED", target_type="donation_match", target_id=m.id, reason=text,
                           details={"review_deadline_at": p.review_deadline_at.isoformat()})
        s.flush()
        return _admin_out(s, admin, m)


def admin_complete(session: Session, admin: Principal, match_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    text = _reason(reason)
    session.rollback()
    m0 = _admin_donation(session, admin, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        _offer, m = _under_review_locked(s, m0)
        _complete(s, m, ActorType.ADMIN, admin.id, by_charity=None, reason=text)  # T13 ADMIN + P5
        _both(s, m, "DONATION_RESOLVED", {"outcome": Outcome.COMPLETED.value})
        write_admin_action(s, admin_id=admin.id, action="DONATION_COMPLETED", target_type="donation_match", target_id=m.id, reason=text)
        s.flush()
        return _admin_out(s, admin, m)


def admin_cancel(session: Session, admin: Principal, match_id: uuid.UUID, reason: str | None) -> dict[str, Any]:
    text = _reason(reason)
    session.rollback()
    m0 = _admin_donation(session, admin, match_id)
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        offer, m = _under_review_locked(s, m0)
        T.cancel_under_review(s, offer.id, admin.id, text)  # T14
        I.cancel_confirmed_match_for_offer(s, offer.id, admin.id, text, actor_type=ActorType.ADMIN)  # P4: I3 + TR6
        record_outcome(s, m.id, Outcome.FAILED_COLLECTION, text, ActorType.ADMIN, admin.id)
        _both(s, m, "DONATION_RESOLVED", {"outcome": Outcome.FAILED_COLLECTION.value})
        write_admin_action(s, admin_id=admin.id, action="DONATION_CANCELLED", target_type="donation_match", target_id=m.id, reason=text)
        s.flush()
        return _admin_out(s, admin, m)


# ============================================================================ the donation page (C11)


def confirmation_out(c: HandoffConfirmation) -> dict[str, Any]:
    return {"side": c.side, "answer": c.answer, "received_quantity": qty(c.received_quantity), "note": c.note, "reason": c.reason,
            "at": c.created_at}


def page_fields(session: Session, m: DonationMatch, offer: Offer, side: str | None, principal: Principal) -> dict[str, Any]:
    """The 2.7 part of the donation page: confirmations, outcome, Under Review, actions, timeline entries."""
    confs = confirmations_of(session, m.id)
    outcome = session.get(DonationOutcome, m.id)
    p = session.get(DonationProgress, m.id)
    now = utcnow()
    under_review = None
    if offer.status == OfferStatus.UNDER_REVIEW and p is not None and p.under_review_since is not None:
        under_review = {"since": p.under_review_since, "route": p.under_review_route, "review_deadline_at": p.review_deadline_at,
                        "age_hours": int((now - p.under_review_since).total_seconds() // 3600)}
    actions: list[str] = []
    if side is not None and may_confirm(session, m, offer, side):
        actions += ["CONFIRM_HANDED_OVER" if side == Side.DONOR else "CONFIRM_RECEIVED", "CONFIRM_DID_NOT_HAPPEN"]
    if principal.is_admin and m.status == MatchStatus.CONFIRMED:
        if offer.status in (OfferStatus.MATCHED, OfferStatus.COLLECTED) and dcc.unresolved_report_exists(session, m.id):
            actions.append("ADMIN_MOVE_UNDER_REVIEW")
        if offer.status == OfferStatus.UNDER_REVIEW:
            actions += ["ADMIN_EXTEND", "ADMIN_COMPLETE", "ADMIN_CANCEL"]
    receiver_conf = confs.get(Side.RECEIVER.value)
    timeline = [{"at": c.created_at, "source": "CONFIRMATION", "event": c.answer, "actor_name": session.get(Account, c.actor_id).name,
                 "detail": c.reason or c.note} for c in confs.values()]
    if outcome is not None:
        timeline.append({"at": outcome.created_at, "source": "OUTCOME", "event": outcome.outcome,
                         "actor_name": "System" if outcome.actor_type == ActorType.SYSTEM else (
                             "Administrator" if outcome.actor_type == ActorType.ADMIN else session.get(Account, outcome.actor_id).name),
                         "detail": outcome.reason})
    return {
        "confirmations": [confirmation_out(c) for c in sorted(confs.values(), key=lambda c: c.created_at)],
        "outcome": None if outcome is None else {"outcome": outcome.outcome, "reason": outcome.reason, "actor_type": outcome.actor_type,
                                                 "at": outcome.created_at},
        "under_review": under_review,
        "received_quantity": qty(receiver_conf.received_quantity) if receiver_conf is not None else None,
        "actions": actions,
        "timeline": timeline,
    }


def under_review_age(session: Session, match_id: uuid.UUID) -> int | None:
    p = session.get(DonationProgress, match_id)
    if p is None or p.under_review_since is None:
        return None
    return int((utcnow() - p.under_review_since).total_seconds() // 3600)

