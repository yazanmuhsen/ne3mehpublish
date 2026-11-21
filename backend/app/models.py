"""Imports every model module so Base.metadata is complete (Alembic, worker, tests)."""

from __future__ import annotations


def load_all_models() -> None:
    import app.core.audit  # noqa: F401
    import app.core.auth.models  # noqa: F401
    import app.core.files  # noqa: F401
    import app.core.jobs.models  # noqa: F401
    import app.core.settings  # noqa: F401

    # Business modules add their models here, e.g. `import app.modules.ovam.models`.
