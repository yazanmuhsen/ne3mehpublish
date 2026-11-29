"""Module 2.4 background work (SD §12.3): request expiry.

GR-09: a request past its open-until date is already EXPIRED on every read and action; this job only
records it (T8, SYSTEM), cancels its open proposals (P3, REQUEST_EXPIRED) and notifies the charity
(REQUEST_EXPIRED) and P3's counterparties (PROPOSAL_CANCELLED). Confirmed matches are unaffected
(MATCHED requests never expire). Hourly at minute 10 — the first run after midnight Asia/Amman is
the daily pass, the others are the catch-up. Idempotent: one conditional update per request, each
in its own transaction.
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
from app.modules.cnm import stubs, transitions as T
from app.modules.cnm.models import Request, RequestStatus

log = logging.getLogger("ne3meh.cnm.jobs")


def due_request_ids() -> list[uuid.UUID]:
    today = amman_now().date()
    with new_session() as s:
        return list(s.execute(
            select(Request.id).where(Request.status == RequestStatus.OPEN.value, Request.open_until < today).order_by(Request.id)
        ).scalars())


def expire_request(request_id: uuid.UUID) -> bool:
    """Record one expiry with its effects in one transaction. False when nothing was left to do."""
    with unit_of_work() as uow:
        r = T.lock_request(uow.session, request_id)
        if not T.expire(uow.session, r):
            return False
        for x in stubs.cancel_open_proposals_for_request(uow.session, r.id, "REQUEST_EXPIRED"):  # P3
            na.notify(uow.session, [x.account_id], x.event, x.params, x.target)
        na.notify(uow.session, [r.owner_id], na.EventCode.REQUEST_EXPIRED, {"item_name": r.item_name, "category": r.category},
                  ("REQUEST", r.id))
        return True


def expire_due_requests() -> int:
    done = 0
    for request_id in due_request_ids():
        try:
            done += expire_request(request_id)
        except Exception:  # noqa: BLE001 — one failing request never stops the others; retried next hour
            log.exception("request expiry failed for %s", request_id)
    return done


@periodic("cnm_request_expiry_hourly", CronTrigger(minute=10, timezone=AMMAN))
def request_expiry() -> None:
    log.info("request expiry: %d request(s) recorded as EXPIRED", expire_due_requests())
