"""Fixtures for module 2.14: completed donations through the real 2.5 → 2.6 → 2.7 flow (as in 2.10 / 2.13); platform settings restored."""

from __future__ import annotations

from collections.abc import Iterator

import pytest
from sqlalchemy import text

from app.core.db import get_engine
from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, donor2, propose, reset_matching_state  # noqa: F401 (fixtures)
from tests.orr.conftest import completed  # noqa: F401


@pytest.fixture(autouse=True)
def restore_recognition_settings() -> Iterator[None]:
    """platform_settings is kept between tests: put the Part I §6 recognition defaults back."""
    yield
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE platform_settings SET top_contributors_n = 10, ranking_weight_completed = 30, ranking_weight_kg = 30, "
                          "ranking_weight_consistency = 20, ranking_weight_rating = 20, max_active_placements = 5 WHERE id = 1"))


def set_settings(**values: int) -> None:
    sets = ", ".join(f"{k} = :{k}" for k in values)
    with get_engine().begin() as conn:
        conn.execute(text(f"UPDATE platform_settings SET {sets} WHERE id = 1"), values)
