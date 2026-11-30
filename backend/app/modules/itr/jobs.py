"""Module 2.10 background work: report generation (SD §12.3), on every worker loop."""

from __future__ import annotations

from app.core.jobs.pollers import outbox_poller
from app.modules.itr import service


@outbox_poller("itr_reports")
def reports() -> int:
    handled = 0
    while handled < 5:
        report_id = service.claim_report()
        if report_id is None:
            break
        service.generate(report_id)
        handled += 1
    return handled
