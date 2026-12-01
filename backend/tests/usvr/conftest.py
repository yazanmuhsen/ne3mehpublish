"""Fixtures for module 2.16. The core clock is fixed at 2026-11-21 09:00 UTC = 12:00 in Amman."""

from __future__ import annotations

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app.core.auth.models import Category as OrgCategory
from app.core.db import get_engine
from tests.aidm.conftest import admin, charity, charity2, donor  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick
from tests.conftest import login, make_account


@pytest.fixture
def school(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.SCHOOL, name="Amman Model School")
    return acc, login(client, acc)


@pytest.fixture
def independent(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.INDEPENDENT_VOLUNTEER, name="Helping Hands")
    set_participants(acc.id, 8)
    return acc, login(client, acc)


def set_participants(account_id: uuid.UUID, n: int) -> None:
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE account SET participant_count = :n WHERE id = :id"), {"n": n, "id": account_id})


def set_pin(account_id: uuid.UUID, lat: float, lng: float) -> None:
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE account SET latitude = :a, longitude = :b WHERE id = :id"), {"a": lat, "b": lng, "id": account_id})


def body(**over: Any) -> dict[str, Any]:
    b = {"client_request_id": str(uuid.uuid4()), "title": "Food parcel packing day", "activity_description": "Packing 300 parcels.",
         "responsibilities": "Sorting, packing, loading.", "volunteers_needed": 20, "address_text": "45 University St, Amman",
         "latitude": 31.99, "longitude": 35.87, "date": "2026-11-28", "start_time": "09:00", "end_time": "13:00",
         "required_skills": None, "minimum_age": 14}
    b.update(over)
    return b


def publish(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    r = client.post("/api/v1/opportunities", headers=headers, json=body(**over))
    assert r.status_code == 201, r.text
    tick()
    return r.json()["opportunity"]


def apply_body(count: int, **over: Any) -> dict[str, Any]:
    b = {"client_request_id": str(uuid.uuid4()), "participant_count": count, "note": None, "contact_name": "Rana Haddad",
         "contact_phone": "+962776661234", "declaration_accepted": True}
    b.update(over)
    return b


def apply(client: TestClient, headers: dict[str, str], opp_id: str, count: int, **over: Any):  # noqa: ANN201
    r = client.post(f"/api/v1/opportunities/{opp_id}/applications", headers=headers, json=apply_body(count, **over))
    tick()
    return r


def decide(client: TestClient, headers: dict[str, str], app_id: str, action: str = "accept", **body_: Any):  # noqa: ANN201
    r = client.post(f"/api/v1/applications/{app_id}/{action}", headers=headers, json=body_)
    tick()
    return r
