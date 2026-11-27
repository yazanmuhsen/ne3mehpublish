"""Module 2.8 background work (brief §7): the push and email senders on every worker poll, and a
daily purge of finished email_outbox rows (job rows, GR-11 / SD: kept 30 days)."""

from __future__ import annotations

import logging
from datetime import timedelta

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import delete

from app.core.clock import AMMAN, utcnow
from app.core.db import unit_of_work
from app.core.jobs.pollers import outbox_poller
from app.core.jobs.scheduler import periodic
from app.modules.na.models import EmailOutbox
from app.modules.na.senders import run_email_once, run_push_once

log = logging.getLogger("ne3meh.na.jobs")

FINISHED_EMAIL_KEEP = timedelta(days=30)


@outbox_poller("na_push")
def push_poller() -> int:
    return run_push_once()


@outbox_poller("na_email")
def email_poller() -> int:
    return run_email_once()


def purge_finished_emails() -> int:
    with unit_of_work() as uow:
        return uow.session.execute(
            delete(EmailOutbox).where(EmailOutbox.finished_at < utcnow() - FINISHED_EMAIL_KEEP)
        ).rowcount or 0


@periodic("na_housekeeping_daily", CronTrigger(hour=2, minute=15, timezone=AMMAN))
def housekeeping() -> None:
    log.info("na housekeeping: %d finished email row(s) purged", purge_finished_emails())
