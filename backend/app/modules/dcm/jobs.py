"""Module 2.2 background work (SD §12.3): offer expiry.

GR-09: an offer past its end date is already EXPIRED on every read and action; this job only
records it (T7, SYSTEM), cancels its open proposals (P2, OFFER_EXPIRED) and notifies the donor
(OFFER_EXPIRED) and P2's counterparties (PROPOSAL_CANCELLED). It runs hourly at minute 5 — the
first run after midnight Asia/Amman is the daily pass, the others are the catch-up. Idempotent:
each offer is a conditional update in its own transaction.
"""

from __future__ import annotations

import logging
import uuid

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import select

from app.core.clock import AMMAN, amman_now
from app.core.db import new_session, unit_of_work
from app.core.jobs.scheduler import periodic
from app.modules import na
from app.modules.dcm import stubs, transitions as T
from app.modules.dcm.models import Offer, OfferStatus

log = logging.getLogger("ne3meh.dcm.jobs")


def due_offer_ids() -> list[uuid.UUID]:
    today = amman_now().date()
    with new_session() as s:
        return list(s.execute(
            select(Offer.id).where(Offer.status == OfferStatus.AVAILABLE.value, Offer.availability_end < today).order_by(Offer.id)
        ).scalars())


def expire_offer(offer_id: uuid.UUID) -> bool:
    """Record one expiry with its effects in one transaction. False when nothing was left to do."""
    with unit_of_work() as uow:
        offer = T.lock_offer(uow.session, offer_id)
        if not T.expire(uow.session, offer):
            return False
        for r in stubs.cancel_open_proposals_for_offer(uow.session, offer.id, "OFFER_EXPIRED"):  # P2
            na.notify(uow.session, [r.account_id], r.event, r.params, r.target)
        na.notify(uow.session, [offer.owner_id], na.EventCode.OFFER_EXPIRED, {"item_name": offer.item_name}, ("OFFER", offer.id))
        return True


def expire_due_offers() -> int:
    done = 0
    for offer_id in due_offer_ids():
        try:
            done += expire_offer(offer_id)
        except Exception:  # noqa: BLE001 — one failing offer never stops the others; it is retried next hour
            log.exception("offer expiry failed for %s", offer_id)
    return done


@periodic("dcm_offer_expiry_hourly", CronTrigger(minute=5, timezone=AMMAN))
def offer_expiry() -> None:
    log.info("offer expiry: %d offer(s) recorded as EXPIRED", expire_due_offers())
