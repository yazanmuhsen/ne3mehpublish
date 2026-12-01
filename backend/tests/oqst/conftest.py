"""Fixtures for module 2.15: completed donations through the real flow (as in 2.13/2.14); tag definitions and the
tag criteria in platform_settings restored after each test (both are kept between tests)."""

from __future__ import annotations

from collections.abc import Iterator

import pytest
from sqlalchemy import text

from app.core.db import get_engine
from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, donor2, propose, reset_matching_state  # noqa: F401 (fixtures)
from tests.orr.conftest import by_charity, completed, review  # noqa: F401


@pytest.fixture(autouse=True)
def restore_tags() -> Iterator[None]:
    yield
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE tag SET version = 1, mode = CASE code WHEN 'VERIFIED' THEN 'DERIVED' WHEN 'PREMIUM' THEN 'RECOMMENDED' "
                          "ELSE 'AUTOMATIC' END"))
        conn.execute(text("UPDATE platform_settings SET tag_highly_rated_min_average = 4.5, tag_highly_rated_min_reviews = 5, "
                          "tag_premium_min_average = 4.5, tag_premium_min_reviews = 10, tag_premium_min_completed = 20, "
                          "top_contributors_n = 10, tag_reassessment_schedule = 'MONTHLY' WHERE id = 1"))


def set_settings(**values: object) -> None:
    sets = ", ".join(f"{k} = :{k}" for k in values)
    with get_engine().begin() as conn:
        conn.execute(text(f"UPDATE platform_settings SET {sets} WHERE id = 1"), values)
