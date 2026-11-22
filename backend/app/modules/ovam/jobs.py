"""Module 2.1 background work (brief §7).

Daily housekeeping at 02:00 Asia/Amman, run by the scheduler leader only. It deletes rows GR-11
allows to delete (SD §6.6): sessions, reset tokens, rate-limit windows and finished job rows.
Nothing here decides an outcome (GR-09): an idle session is already refused by `authenticate`,
an expired token by confirm, and a login lock ends by itself (`locked_until` is compared at login).

Sessions ended or idle for less than the idle limit are kept for a while, so an app that
was signed out by a suspension still receives ACCOUNT_SUSPENDED on its next call (AC-OVAM-38).
"""

from __future__ import annotations

import logging
from dataclasses import dataclass
from datetime import timedelta

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import delete, or_
from sqlalchemy.orm import Session

from app.core.auth.models import AuthSession
from app.core.clock import AMMAN, utcnow
from app.core.db import unit_of_work
from app.core.jobs.models import Job, JobStatus
from app.core.jobs.scheduler import periodic
from app.core.settings import get_platform_settings
from app.modules.ovam.models import PasswordResetToken, RateLimitCounter

log = logging.getLogger("ne3meh.ovam.jobs")

RATE_LIMIT_KEEP = timedelta(hours=1)
FINISHED_JOB_KEEP = timedelta(days=30)


@dataclass(frozen=True)
class HousekeepingResult:
    sessions: int
    reset_tokens: int
    rate_limit_windows: int
    jobs: int


def purge(session: Session) -> HousekeepingResult:
    """One housekeeping pass inside the caller's transaction."""
    now = utcnow()
    idle_cutoff = now - timedelta(minutes=get_platform_settings(session).session_idle_minutes)

    sessions = session.execute(
        delete(AuthSession).where(
            or_(
                AuthSession.ended_at < idle_cutoff,
                (AuthSession.ended_at.is_(None)) & (AuthSession.last_seen_at < idle_cutoff),
            )
        )
    ).rowcount
    tokens = session.execute(
        delete(PasswordResetToken).where(
            or_(
                PasswordResetToken.used_at.is_not(None),
                PasswordResetToken.invalidated_at.is_not(None),
                PasswordResetToken.expires_at <= now,
            )
        )
    ).rowcount
    windows = session.execute(delete(RateLimitCounter).where(RateLimitCounter.window_start < now - RATE_LIMIT_KEEP)).rowcount
    jobs = session.execute(
        delete(Job).where(
            Job.status.in_([JobStatus.DONE.value, JobStatus.FAILED.value]),
            Job.finished_at < now - FINISHED_JOB_KEEP,
        )
    ).rowcount
    return HousekeepingResult(sessions, tokens, windows, jobs)


@periodic("ovam_housekeeping_daily", CronTrigger(hour=2, minute=0, timezone=AMMAN))
def housekeeping() -> None:
    with unit_of_work() as uow:
        result = purge(uow.session)
    log.info("housekeeping done: %s", result)
