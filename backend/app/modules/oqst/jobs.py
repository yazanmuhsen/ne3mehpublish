"""Module 2.15 tag reassessment (FR-OQST-05, SD §12.3): every 15 minutes the worker checks the current period key
(DAILY / WEEKLY / MONTHLY from `tag_reassessment_schedule`); exactly one run per key does the work.

`python -m app.modules.oqst.jobs` runs one reassessment now under a one-off key (demos and checks).
"""

from __future__ import annotations

import logging

from apscheduler.triggers.cron import CronTrigger

from app.core.clock import AMMAN, utcnow
from app.core.jobs.scheduler import periodic
from app.modules.oqst.service import run_reassessment

log = logging.getLogger("ne3meh.oqst.jobs")


@periodic("oqst_tag_reassessment", CronTrigger(minute="*/15", timezone=AMMAN))
def tag_reassessment() -> None:
    run_reassessment()


if __name__ == "__main__":
    from app.models import load_all_models

    load_all_models()
    logging.basicConfig(level=logging.INFO)
    result = run_reassessment(key=utcnow().strftime("RUN-%m%d%H%M"))
    print(result if result is not None else "already ran for this key")
