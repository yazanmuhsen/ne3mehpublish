"""Module 2.5 background work (SD §12.3): matching runs (P11) and explanations on every worker loop;
proposal expiry / window end (P12) and the deferred-pair check (P13) every minute."""

from __future__ import annotations

from apscheduler.triggers.cron import CronTrigger

from app.core.clock import AMMAN
from app.core.jobs.pollers import outbox_poller
from app.core.jobs.scheduler import periodic
from app.modules.aidm import engine, explain


@outbox_poller("aidm_matching_runs")
def matching_runs() -> int:
    handled = 0
    while handled < 10 and engine.run_once():
        handled += 1
    return handled


@outbox_poller("aidm_explanations")
def explanations() -> int:
    return explain.explain_pending()


@periodic("aidm_match_expiry", CronTrigger(minute="*", timezone=AMMAN))
def match_expiry() -> None:
    engine.expire_matches()


@periodic("aidm_deferred_retry", CronTrigger(minute="*", timezone=AMMAN))
def deferred_retry() -> None:
    engine.deferred_tick()
