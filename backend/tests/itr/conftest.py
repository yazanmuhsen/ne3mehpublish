"""Fixtures for module 2.10: completed donations through the real 2.5 → 2.6 → 2.7 flow; the seeded KG_PER_MEAL factor."""

from __future__ import annotations

from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app.core.db import get_engine
from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, propose, reset_matching_state  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick
from tests.dcc.conftest import proposal

PERIOD = {"from": "2026-11-01", "to": "2026-11-30"}


@pytest.fixture(autouse=True)
def seeded_factor() -> None:
    """Migration 0011 seeds KG_PER_MEAL; the test cleanup empties every table, so seed it again (A-10)."""
    with get_engine().begin() as conn:
        conn.execute(text("INSERT INTO impact_factor (id, kind, name, value, unit, category, source, effective_date, created_at) "
                          "VALUES (gen_random_uuid(), 'KG_PER_MEAL', 'Kilograms of food per meal', 0.5, 'kg/meal', NULL, "
                          "'Part I §6 default (A-10)', DATE '2000-01-01', now()) ON CONFLICT DO NOTHING"))


def donation(client: TestClient, donor, charity, **over: Any) -> str:  # noqa: ANN001
    """A confirmed donation with an agreed arrangement; returns its id."""
    _o, _r, m = propose(client, donor, charity, **over)
    tick()
    client.post(f"/api/v1/matches/{m.id}/accept", headers=charity[1])
    tick()
    client.post(f"/api/v1/matches/{m.id}/accept", headers=donor[1])
    did = str(m.id)
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=donor[1], json=proposal())
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    tick()
    return did


def complete(client: TestClient, donor, charity, did: str, received: str, note: str | None = None) -> None:  # noqa: ANN001
    assert client.post(f"/api/v1/donations/{did}/confirmations", headers=donor[1], json={"answer": "HANDED_OVER"}).status_code == 200
    tick()
    body = {"answer": "RECEIVED", "received_quantity": received} | ({"note": note} if note else {})
    r = client.post(f"/api/v1/donations/{did}/confirmations", headers=charity[1], json=body)
    assert r.json()["donation"]["offer_status"] == "COMPLETED", r.text
    tick()
