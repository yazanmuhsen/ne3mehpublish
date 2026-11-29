"""Module 2.7 timers (SD §7.6, FR-THC-06, FR-NA-03.1): every minute, one transaction per donation,
idempotent through the *_sent_for / *_sent_at columns. Correctness never depends on timing (GR-09):
everything is re-checked inside the transaction (a confirmation may have just arrived).

While the offer is Under Review the timers stop. A restricted party counts as silent (2.8 sends it nothing).
"""

from __future__ import annotations

import logging
import uuid
from datetime import timedelta

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import select

from app.core.audit import ActorType
from app.core.clock import AMMAN, utcnow
from app.core.db import new_session, unit_of_work
from app.core.jobs.scheduler import periodic
from app.core.settings import get_platform_settings
from app.modules import na
from app.modules.aidm.models import DonationMatch, MatchStatus
from app.modules.dcc.models import Arrangement, ArrangementStatus, Side
from app.modules.dcm.models import Offer, OfferStatus
from app.modules.thc import service as S
from app.modules.thc.models import Route

log = logging.getLogger("ne3meh.thc.jobs")


def due_donations() -> list[uuid.UUID]:
    with new_session() as s:
        return list(s.execute(
            select(DonationMatch.id).join(Offer, Offer.id == DonationMatch.offer_id)
            .where(DonationMatch.status == MatchStatus.CONFIRMED.value,
                   Offer.status.in_([OfferStatus.MATCHED.value, OfferStatus.COLLECTED.value]))
            .order_by(DonationMatch.id)
        ).scalars())


def tick_donation(match_id: uuid.UUID) -> list[str]:
    """Run every timer rule for one donation; returns what happened (for tests and logs)."""
    done: list[str] = []
    now = utcnow()
    with unit_of_work() as uow:
        s = uow.session
        m0 = s.get(DonationMatch, match_id)
        offer, _r, m = S._lock_donation(s, m0)
        if m.status != MatchStatus.CONFIRMED or offer.status not in (OfferStatus.MATCHED, OfferStatus.COLLECTED):
            return done
        cfg = get_platform_settings(s)
        p = S.ensure_progress(s, m.id)
        a = s.get(Arrangement, m.id)
        agreed = S.agreed_instant(a)
        confs = S.confirmations_of(s, m.id)
        sides = {Side.DONOR.value: m.donor_id, Side.RECEIVER.value: m.receiver_id}
        target = ("MATCH", m.id)

        # Collection reminders (FR-NA-03.1): only while AGREED (a pending change pauses them, AC-DCC-03).
        if agreed is not None and a.status == ArrangementStatus.AGREED and not confs and now < agreed:
            for hours, column in ((cfg.collection_reminder_first_hours, "reminder_24_sent_for"),
                                  (cfg.collection_reminder_second_hours, "reminder_2_sent_for")):
                if now >= agreed - timedelta(hours=hours) and getattr(p, column) != agreed:
                    na.notify(s, list(sides.values()), "COLLECTION_REMINDER",
                              {"hours": hours, "date": a.agreed_date.isoformat(), "start_time": a.agreed_time.strftime("%H:%M")},
                              target, dedupe_extra=f"{hours}:{agreed.isoformat()}")
                    setattr(p, column, agreed)
                    done.append(f"COLLECTION_REMINDER_{hours}")

        # CONFIRM_HANDOFF once the agreed time is reached (FR-THC-04).
        if agreed is not None and now >= agreed:
            for side, column in ((Side.DONOR.value, "confirm_donor_sent_for"), (Side.RECEIVER.value, "confirm_receiver_sent_for")):
                if side not in confs and getattr(p, column) != agreed:
                    na.notify(s, [sides[side]], "CONFIRM_HANDOFF", {}, target, dedupe_extra=agreed.isoformat())
                    setattr(p, column, agreed)
                    done.append(f"CONFIRM_HANDOFF_{side}")

        if len(confs) == 1 and p.first_confirmation_at is not None:
            missing = next(side for side in sides if side not in confs)
            # 24 h after the first confirmation: remind the missing party (AC-THC-02).
            if p.confirmation_reminder_sent_at is None and now >= p.first_confirmation_at + timedelta(hours=cfg.second_confirmation_reminder_hours):
                na.notify(s, [sides[missing]], "CONFIRMATION_REMINDER", {}, target, dedupe_extra=p.first_confirmation_at.isoformat())
                p.confirmation_reminder_sent_at = now
                done.append("CONFIRMATION_REMINDER")
            # 48 h after it (the review deadline): Under Review.
            if p.review_deadline_at is not None and now >= p.review_deadline_at:
                S.to_under_review(s, m, Route.CONFIRMATION_TIMEOUT, ActorType.SYSTEM, None)
                done.append("UNDER_REVIEW_CONFIRMATION_TIMEOUT")
        elif not confs and agreed is not None and now >= agreed + timedelta(hours=cfg.no_confirmation_limit_hours):
            S.to_under_review(s, m, Route.NO_CONFIRMATION_AFTER_AGREED_TIME, ActorType.SYSTEM, None)
            done.append("UNDER_REVIEW_NO_CONFIRMATION")
        elif not confs and agreed is None and now >= m.confirmed_at + timedelta(days=cfg.no_arrangement_limit_days):
            S.to_under_review(s, m, Route.NO_ARRANGEMENT, ActorType.SYSTEM, None)
            done.append("UNDER_REVIEW_NO_ARRANGEMENT")
        p.updated_at = now
    return done


def run_timers() -> int:
    handled = 0
    for match_id in due_donations():
        try:
            if tick_donation(match_id):
                handled += 1
        except Exception:  # noqa: BLE001 - one donation never stops the others
            log.exception("handoff timers failed for %s", match_id)
    return handled


@periodic("thc_timers", CronTrigger(minute="*", timezone=AMMAN))
def handoff_timers() -> None:
    run_timers()
