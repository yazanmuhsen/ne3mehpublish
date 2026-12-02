"""Imports every model module so Base.metadata is complete (Alembic, worker, tests)."""

from __future__ import annotations


def load_all_models() -> None:
    import app.core.audit  # noqa: F401
    import app.core.auth.models  # noqa: F401
    import app.core.files  # noqa: F401
    import app.core.jobs.models  # noqa: F401
    import app.core.settings  # noqa: F401

    import app.modules.ovam.models  # noqa: F401 (2.1)
    import app.modules.na.models  # noqa: F401 (2.8)
    import app.modules.dcm.models  # noqa: F401 (2.2)
    import app.modules.cnm.models  # noqa: F401 (2.4)
    import app.modules.aidie.models  # noqa: F401 (2.3)
    import app.modules.aidm.models  # noqa: F401 (2.5)
    import app.modules.dcc.models  # noqa: F401 (2.6)
    import app.modules.thc.models  # noqa: F401 (2.7)
    import app.modules.itr.models  # noqa: F401 (2.10)
    import app.modules.orr.models  # noqa: F401 (2.13)
    import app.modules.ora.models  # noqa: F401 (2.14)
    import app.modules.oqst.models  # noqa: F401 (2.15)
    import app.modules.usvr.models  # noqa: F401 (2.16)
    import app.modules.am.models  # noqa: F401 (2.11)
    import app.modules.na.service  # noqa: F401 (2.8: registers the logout hook)


def load_all_jobs() -> None:
    """Imports every module's job handlers and periodic tasks (worker, tests)."""
    import app.modules.ovam.jobs  # noqa: F401 (2.1)
    import app.modules.na.jobs  # noqa: F401 (2.8: push/email pollers, housekeeping)
    import app.modules.dcm.jobs  # noqa: F401 (2.2: offer expiry)
    import app.modules.cnm.jobs  # noqa: F401 (2.4: request expiry)
    import app.modules.aidie.jobs  # noqa: F401 (2.3: extraction worker, stuck check)
    import app.modules.aidm.jobs  # noqa: F401 (2.5: matching runs, explanations, expiry, deferred pairs)
    import app.modules.thc.jobs  # noqa: F401 (2.7: handoff timers)
    import app.modules.itr.jobs  # noqa: F401 (2.10: report generation)
    import app.modules.oqst.jobs  # noqa: F401 (2.15: tag reassessment)
