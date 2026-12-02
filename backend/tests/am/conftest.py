"""Fixtures for module 2.11. Clock: 2026-11-21 09:00 UTC (Amman 12:00). Platform settings restored after each test."""

from __future__ import annotations

import uuid
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app.core.db import get_engine
from tests.aidm.conftest import admin, ai, charity, charity2, donor, donor2, reset_matching_state  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick
from tests.itr.conftest import complete, donation  # noqa: F401
from tests.orr.conftest import by_charity, completed, review  # noqa: F401


@pytest.fixture(autouse=True)
def restore_platform_settings() -> Iterator[None]:
    yield
    with get_engine().begin() as conn:
        conn.execute(text(
            "UPDATE platform_settings SET version = 1, login_lockout_minutes = 15, password_reset_validity_minutes = 60, "
            "collection_reminder_first_hours = 24, collection_reminder_second_hours = 2, second_confirmation_reminder_hours = 24, "
            "under_review_limit_hours = 48, no_confirmation_limit_hours = 48, no_arrangement_limit_hours = 168, under_review_highlight_days = 5, "
            "top_contributors_n = 10, ranking_weight_completed = 30, ranking_weight_kg = 30, ranking_weight_consistency = 20, "
            "ranking_weight_rating = 20, max_active_placements = 5, tag_reassessment_schedule = 'MONTHLY' WHERE id = 1"))


def report_donation(client: TestClient, headers: dict[str, str], did: str, description: str = "Nobody came at the agreed time."):  # noqa: ANN201
    r = client.post(f"/api/v1/donations/{did}/reports", headers=headers,
                    json={"client_request_id": str(uuid.uuid4()), "problem_type": "NO_SHOW", "description": description})
    assert r.status_code == 201, r.text
    tick()
    return r.json()["report"]


def settings_body(**over: object) -> dict[str, object]:
    b: dict[str, object] = {
        "lockout_minutes": 15, "reset_link_minutes": 60, "collection_reminder_first_hours": 24, "collection_reminder_second_hours": 2,
        "confirmation_reminder_hours": 24, "under_review_limit_hours": 48, "no_confirmation_after_agreed_hours": 48,
        "no_arrangement_limit_hours": 168, "under_review_highlight_days": 5, "top_contributors_n": 10,
        "ranking_weights": {"completed": 30, "estimated_kg": 30, "consistency": 20, "rating": 20}, "max_active_placements": 5,
        "tag_reassessment_schedule": "MONTHLY", "expected_version": 1,
    }
    b.update(over)
    return b
