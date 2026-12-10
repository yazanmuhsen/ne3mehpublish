"""Fixtures for the integration phase (P16 STEP 2): whole flows through the API on the real database,
with the fixed core clock (2026-11-21 09:00 UTC = 12:00 in Amman).

Nothing inside the application is replaced except the AI provider, chosen like configuration does:
`demo_ai` installs the scripted DemoAi (AI available), `no_ai` the StubAi (AI unavailable, NFR-REL-05).
`work()` does what the worker process does: job rows, then every outbox poller (matching runs,
explanations, extractions, reports, push and email), until nothing is left. `run_periodic()` runs the
scheduled tasks once, as the scheduler would at the current (moved) time.
"""

from __future__ import annotations

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.ai.demo import DemoAi
from app.core.ai.stub import StubAi
from app.core.auth.models import Category as OrgCategory
from app.core.auth.models import Role
from app.core.db import new_session
from app.core.jobs import dispatch_once
from app.core.jobs.pollers import run_pollers
from app.core.jobs.scheduler import registered_tasks
from app.modules.aidie import jobs as aidie_jobs
from app.modules.aidm import engine, explain
from app.modules.na.models import Notification
from tests.aidm.conftest import d, reset_matching_state  # noqa: F401 (autouse fixture)
from tests.am.conftest import restore_platform_settings  # noqa: F401 (autouse fixture)
from tests.cnm.conftest import tick
from tests.conftest import login, make_account
from tests.itr.conftest import seeded_factor  # noqa: F401 (autouse fixture)


def _install(monkeypatch: pytest.MonkeyPatch, provider: Any) -> Any:
    for module in (engine, explain, aidie_jobs):
        monkeypatch.setattr(module, "get_ai", lambda: provider)
    return provider


@pytest.fixture
def demo_ai(monkeypatch: pytest.MonkeyPatch) -> DemoAi:
    return _install(monkeypatch, DemoAi())


@pytest.fixture
def no_ai(monkeypatch: pytest.MonkeyPatch) -> StubAi:
    return _install(monkeypatch, StubAi())


def work(rounds: int = 50) -> None:
    """Everything the worker would do now."""
    for _ in range(rounds):
        busy = False
        while dispatch_once():
            busy = True
        while run_pollers():
            busy = True
        if not busy:
            return
    raise AssertionError("the worker never became idle")


def run_periodic() -> None:
    """Every scheduled task once (they only record and notify what is already in effect, GR-09), then the worker."""
    for task in registered_tasks().values():
        task.fn()
    work()


def events(account_id: uuid.UUID) -> list[str]:
    """Event codes in the account's notification center, oldest first."""
    with new_session() as s:
        return list(s.execute(select(Notification.event_code).where(Notification.recipient_id == account_id)
                              .order_by(Notification.created_at, Notification.id)).scalars())


def org(client: TestClient, category: OrgCategory, name: str, **kw: Any):  # noqa: ANN201
    acc = make_account(category=category, name=name, **kw)
    return acc, login(client, acc)


@pytest.fixture
def admin(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(role=Role.ADMIN, name="Admin One")
    return acc, login(client, acc)


@pytest.fixture
def donor(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    return org(client, OrgCategory.BUSINESS, "Jasmine Restaurant")


@pytest.fixture
def donor2(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    return org(client, OrgCategory.BUSINESS, "Green Market")


@pytest.fixture
def charity(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    return org(client, OrgCategory.CHARITY, "Al-Khair Charity")


@pytest.fixture
def charity2(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    return org(client, OrgCategory.CHARITY, "Hope Society")


WINDOW = [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}]


def post_offer(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    """20 kg rice at (31.95, 35.92), available three days, one window tomorrow 10–12."""
    body: dict[str, Any] = {
        "client_request_id": str(uuid.uuid4()), "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "20", "unit": "KG",
        "expiry_date": d(30), "availability_start": d(0), "availability_end": d(3), "notes": None,
        "handling": {"refrigerated": None, "sealed_packaging": True, "fits_passenger_car": True},
        "pickup_address_text": "12 Rainbow St, Amman", "pickup_latitude": 31.95, "pickup_longitude": 35.92, "collection_windows": WINDOW,
    }
    body.update(over)
    tick()
    r = client.post("/api/v1/offers", headers=headers, json=body)
    assert r.status_code == 201, r.text
    return r.json()["offer"]


def post_request(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    """20 kg rice at the same place, open three days, window tomorrow 10–12."""
    body: dict[str, Any] = {
        "client_request_id": str(uuid.uuid4()), "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "20", "unit": "KG",
        "urgency": "LOW", "open_until": d(3), "address_text": "45 University St, Amman", "latitude": 31.95, "longitude": 35.92,
        "collection_windows": WINDOW,
    }
    body.update(over)
    tick()
    r = client.post("/api/v1/requests", headers=headers, json=body)
    assert r.status_code == 201, r.text
    return r.json()["request"]


def proposals(client: TestClient, headers: dict[str, str], filter_: str | None = None) -> list[dict[str, Any]]:
    url = "/api/v1/matches/inbox" + (f"?filter={filter_}" if filter_ else "")
    r = client.get(url, headers=headers)
    assert r.status_code == 200, r.text
    return r.json()["items"]


def accept(client: TestClient, headers: dict[str, str], match_id: str):  # noqa: ANN201
    tick()
    return client.post(f"/api/v1/matches/{match_id}/accept", headers=headers)


def confirmed_donation(client: TestClient, donor, charity, **over: Any) -> tuple[str, dict[str, Any], dict[str, Any]]:  # noqa: ANN001
    """Offer + request → the worker proposes → both accept → CONFIRMED. Returns (donation id, offer, request)."""
    o = post_offer(client, donor[1], **over.get("offer", {}))
    r = post_request(client, charity[1], **over.get("request", {}))
    work()
    [p] = [p for p in proposals(client, charity[1]) if p["offer"]["id"] == o["id"] and p["request"]["id"] == r["id"]]
    assert accept(client, charity[1], p["id"]).status_code == 200
    res = accept(client, donor[1], p["id"])
    assert res.status_code == 200 and res.json()["confirmed"] is True, res.text
    work()
    tick()
    return p["id"], o, r


def agree(client: TestClient, donor, charity, did: str) -> None:  # noqa: ANN001
    """The donor proposes an arrangement for tomorrow 10:30 and the charity accepts it."""
    tick()
    r = client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=donor[1],
                    json={"transport_method": "CHARITY_COLLECTS", "date": d(1), "start_time": "10:30",
                          "location_text": "12 Rainbow St, Amman", "notes": "White van"})
    assert r.status_code == 200, r.text
    tick()
    r = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    assert r.status_code == 200, r.text
    tick()
