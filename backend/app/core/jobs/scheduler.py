"""Periodic tasks (APScheduler). One leader across workers, chosen by a PostgreSQL advisory lock.

Correctness never depends on these timings (GR-09): tasks only record what effective status
already applies, and send notices.
"""

from __future__ import annotations

import logging
from collections.abc import Callable
from dataclasses import dataclass
from typing import Any

from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import Connection, text

from app.core.clock import AMMAN
from app.core.db import get_engine

log = logging.getLogger("ne3meh.scheduler")

SCHEDULER_LOCK_KEY = 0x4E65336D  # "Ne3m": one leader runs the periodic tasks


@dataclass(frozen=True)
class PeriodicTask:
    task_id: str
    fn: Callable[[], None]
    trigger: Any


_TASKS: dict[str, PeriodicTask] = {}


def periodic(task_id: str, trigger: Any) -> Callable[[Callable[[], None]], Callable[[], None]]:
    def register(fn: Callable[[], None]) -> Callable[[], None]:
        if task_id in _TASKS:
            raise ValueError(f"periodic task {task_id!r} already registered")
        _TASKS[task_id] = PeriodicTask(task_id, fn, trigger)
        return fn

    return register


def registered_tasks() -> dict[str, PeriodicTask]:
    return dict(_TASKS)


@periodic("noop_minutely", CronTrigger(minute="*", timezone=AMMAN))
def noop_minutely() -> None:
    """Heartbeat proving the scheduler runs. Modules add real tasks (expiry, timers, retries)."""
    log.info("scheduler heartbeat")


class SchedulerLeader:
    """Holds the advisory lock on a dedicated connection while this process is the leader."""

    def __init__(self) -> None:
        self._conn: Connection | None = None
        self._scheduler: BackgroundScheduler | None = None

    @property
    def is_leader(self) -> bool:
        return self._scheduler is not None

    def try_lead(self) -> bool:
        if self.is_leader:
            if self._still_holding():
                return True
            log.warning("lost the scheduler lock; stopping periodic tasks")
            self.stop()
        conn = get_engine().connect()
        got = conn.execute(text("SELECT pg_try_advisory_lock(:k)"), {"k": SCHEDULER_LOCK_KEY}).scalar()
        conn.commit()
        if not got:
            conn.close()
            return False
        self._conn = conn
        self._scheduler = BackgroundScheduler(timezone=AMMAN)
        for task in _TASKS.values():
            self._scheduler.add_job(task.fn, task.trigger, id=task.task_id, max_instances=1, coalesce=True)
        self._scheduler.start()
        log.info("became scheduler leader with %d periodic task(s)", len(_TASKS))
        return True

    def _still_holding(self) -> bool:
        try:
            assert self._conn is not None
            self._conn.execute(text("SELECT 1"))
            self._conn.commit()
            return True
        except Exception:  # noqa: BLE001 — a dropped connection releases the lock
            return False

    def stop(self) -> None:
        if self._scheduler is not None:
            self._scheduler.shutdown(wait=False)
            self._scheduler = None
        if self._conn is not None:
            try:
                self._conn.execute(text("SELECT pg_advisory_unlock(:k)"), {"k": SCHEDULER_LOCK_KEY})
                self._conn.commit()
            except Exception:  # noqa: BLE001
                pass
            self._conn.close()
            self._conn = None
