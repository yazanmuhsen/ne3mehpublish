"""Fixtures for module 2.4 tests. The core clock is fixed at 2026-11-21 09:00 UTC = 12:00 in Amman."""

from __future__ import annotations

import uuid
from datetime import date, timedelta
from decimal import Decimal
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.core import clock
from app.core.auth.models import Category as OrgCategory
from app.core.db import new_session, unit_of_work
from app.modules.cnm import ledger, stubs
from app.modules.cnm.models import Request
from tests.conftest import login, make_account
from tests.dcm.conftest import create as create_offer

TODAY = date(2026, 11, 21)


def d(n: int) -> str:
    return (TODAY + timedelta(days=n)).isoformat()


def request_body(**over: Any) -> dict[str, Any]:
    body: dict[str, Any] = {
        "client_request_id": str(uuid.uuid4()), "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "8",
        "unit": "KG", "open_until": d(3), "address_text": "University St 45, Amman", "latitude": 32.01, "longitude": 35.87,
        "collection_windows": [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}],
    }
    body.update(over)
    return body


def tick() -> None:
    """One second later on the fixed clock, so log rows written by consecutive steps sort in order."""
    c = clock.get_clock()
    if isinstance(c, clock.FixedClock):
        c.advance(seconds=1)


def create(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    tick()
    r = client.post("/api/v1/requests", headers=headers, json=request_body(**over))
    assert r.status_code == 201, r.text
    return r.json()["request"]


def fields(r) -> set[tuple[str, str]]:  # noqa: ANN001
    return {(f["field"], f["code"]) for f in r.json()["error"].get("fields") or []}


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def stored(request_id: Any) -> Request:
    with new_session() as s:
        return s.get(Request, uuid.UUID(str(request_id)))


def apply(request_id: Any, offer_id: Any, quantity: str, unit: str = "KG", match_id: uuid.UUID | None = None,
          actor_id: uuid.UUID | None = None) -> tuple[uuid.UUID, ledger.LedgerResult]:
    """I2 in its own transaction (as 2.5's confirmation would call it)."""
    mid = match_id or uuid.uuid4()
    tick()
    with unit_of_work() as uow:
        res = ledger.apply_confirmed_match(uow.session, uuid.UUID(str(request_id)), mid, uuid.UUID(str(offer_id)),
                                           Decimal(quantity), unit, actor_id=actor_id)
    return mid, res


def release(match_id: uuid.UUID) -> ledger.LedgerResult | None:
    tick()
    with unit_of_work() as uow:
        return ledger.release_match(uow.session, match_id)


def complete(match_id: uuid.UUID) -> ledger.LedgerResult | None:
    tick()
    with unit_of_work() as uow:
        return ledger.complete_match(uow.session, match_id)


@pytest.fixture
def charity(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201 — every 2.4 test runs on the fixed clock
    acc = make_account(category=OrgCategory.CHARITY, name="Al-Khair Charity")
    return acc, login(client, acc)


@pytest.fixture
def donor(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.BUSINESS, name="Jasmine Restaurant")
    return acc, login(client, acc)


@pytest.fixture
def offer(client: TestClient, donor) -> dict[str, Any]:  # noqa: ANN001
    """A donor's offer the ledger entries point at (the entry keeps the offer id)."""
    return create_offer(client, donor[1])


class RecordingP3:
    """P3/P8 stand-ins: return scripted counterparties and record the calls."""

    def __init__(self) -> None:
        self.p3: list[tuple[uuid.UUID, str]] = []
        self.p8: list[uuid.UUID] = []
        self.recipients: list[uuid.UUID] = []

    def cancel_open(self, session, request_id, reason):  # noqa: ANN001, ANN201
        self.p3.append((request_id, reason))
        return [stubs.Recipient(r, "PROPOSAL_CANCELLED", {"reason": reason}, ("REQUEST", request_id)) for r in self.recipients]

    def matching(self, session, request_id):  # noqa: ANN001, ANN201
        self.p8.append(request_id)


@pytest.fixture
def matching(monkeypatch) -> RecordingP3:  # noqa: ANN001
    rec = RecordingP3()
    monkeypatch.setattr(stubs, "cancel_open_proposals_for_request", rec.cancel_open)
    monkeypatch.setattr(stubs, "request_matching_for_request", rec.matching)
    return rec
