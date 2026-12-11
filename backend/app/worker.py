"""Worker process: `python -m app.worker`.

Runs the job dispatcher loop and, if this process wins the advisory lock, the periodic tasks.
"""

from __future__ import annotations

import logging
import signal
import threading
import time

from app.core.config import get_config, require_safe_production
from app.core.jobs import dispatch_once
from app.core.jobs.pollers import run_pollers
from app.core.jobs.scheduler import SchedulerLeader
from app.core.logging import configure_logging
from app.models import load_all_jobs, load_all_models

log = logging.getLogger("ne3meh.worker")

LEADER_RETRY_SECONDS = 60


def main() -> None:
    configure_logging()
    load_all_models()
    load_all_jobs()
    cfg = get_config()
    require_safe_production(cfg)
    stop = threading.Event()

    def _stop(*_: object) -> None:
        stop.set()

    signal.signal(signal.SIGINT, _stop)
    signal.signal(signal.SIGTERM, _stop)

    leader = SchedulerLeader()
    next_leader_check = 0.0
    log.info("worker started (env=%s)", cfg.env)
    try:
        while not stop.is_set():
            now = time.monotonic()
            if now >= next_leader_check:
                try:
                    leader.try_lead()
                except Exception:  # noqa: BLE001 — database down: keep trying
                    log.exception("scheduler leadership check failed")
                next_leader_check = now + LEADER_RETRY_SECONDS
            try:
                while not stop.is_set() and dispatch_once():
                    pass
            except Exception:  # noqa: BLE001
                log.exception("job dispatch failed")
            # Outbox pollers (2.8 push and email): every poll, so delivery is within 1 min (NFR-PERF-05).
            while not stop.is_set() and run_pollers():
                pass
            stop.wait(cfg.worker_poll_seconds)
    finally:
        leader.stop()
        log.info("worker stopped")


if __name__ == "__main__":
    main()
