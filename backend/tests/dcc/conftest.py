"""Fixtures for module 2.6 tests: a confirmed donation from the 2.5 flow (offer + request → proposal → both accept)."""

from __future__ import annotations

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.db import new_session
from app.modules.na.models import Notification
from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, propose, reset_matching_state  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick


@pytest.fixture
def donation(client: TestClient, donor, charity, ai) -> dict[str, Any]:  # noqa: ANN001, F811
    """A CONFIRMED donation: 20 kg rice (food, expires in 30 days), windows tomorrow 10–12."""
    o, r, m = propose(client, donor, charity)
    assert client.post(f"/api/v1/matches/{m.id}/accept", headers=charity[1]).status_code == 200
    tick()  # the two acceptances one second apart on the fixed clock (the timeline is ordered by time)
    res = client.post(f"/api/v1/matches/{m.id}/accept", headers=donor[1])
    assert res.status_code == 200 and res.json()["confirmed"], res.text
    tick()
    return {"id": str(m.id), "offer": o, "request": r}


def notes(event: str) -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event).order_by(Notification.created_at)).scalars())


def crid() -> str:
    return str(uuid.uuid4())


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def proposal(**over: Any) -> dict[str, Any]:
    body = {"transport_method": "CHARITY_COLLECTS", "date": d(1), "start_time": "10:30", "location_text": "12 Rainbow St, Amman",
            "notes": "White van"}
    body.update(over)
    return body
