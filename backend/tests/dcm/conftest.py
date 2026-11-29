"""Fixtures for module 2.2 tests. The core clock is fixed at 2026-11-21 09:00 UTC = 12:00 in Amman."""

from __future__ import annotations

import uuid
from datetime import date, timedelta
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.core.auth.models import Category as OrgCategory
from app.modules.dcm import stubs
from tests.conftest import login, make_account

TODAY = date(2026, 11, 21)
PNG = bytes.fromhex("89504e470d0a1a0a") + b"\0" * 64


def d(n: int) -> str:
    return (TODAY + timedelta(days=n)).isoformat()


def offer_body(**over: Any) -> dict[str, Any]:
    body: dict[str, Any] = {
        "client_request_id": str(uuid.uuid4()), "item_name": "Rice meals", "category": "COOKED_FOOD", "quantity": "40",
        "unit": "PIECES", "expiry_date": d(3), "availability_start": d(0), "availability_end": d(2), "notes": None,
        "handling": {"refrigerated": True, "sealed_packaging": None, "fits_passenger_car": False},
        "pickup_address_text": "12 Rainbow St, Amman", "pickup_latitude": 31.95, "pickup_longitude": 35.92,
        "collection_windows": [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}],
    }
    body.update(over)
    return body


def create(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    r = client.post("/api/v1/offers", headers=headers, json=offer_body(**over))
    assert r.status_code == 201, r.text
    return r.json()["offer"]


def fields(r) -> set[tuple[str, str]]:  # noqa: ANN001
    return {(f["field"], f["code"]) for f in r.json()["error"].get("fields") or []}


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


@pytest.fixture
def donor(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201 — every 2.2 test runs on the fixed clock
    acc = make_account(category=OrgCategory.BUSINESS)
    return acc, login(client, acc)


@pytest.fixture
def receiver(client: TestClient):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.CHARITY)
    return acc, login(client, acc)


class RecordingP2:
    """P2/P4 stand-ins: return scripted counterparties and record the calls."""

    def __init__(self) -> None:
        self.p2: list[tuple[uuid.UUID, str]] = []
        self.p4: list[tuple[uuid.UUID, str | None]] = []
        self.p8: list[uuid.UUID] = []
        self.recipients: list[uuid.UUID] = []
        self.fail = False

    def cancel_open(self, session, offer_id, reason):  # noqa: ANN001, ANN201
        if self.fail:
            raise RuntimeError("P2 failed")
        self.p2.append((offer_id, reason))
        return [stubs.Recipient(r, "PROPOSAL_CANCELLED", {"reason": reason}, ("OFFER", offer_id)) for r in self.recipients]

    def cancel_match(self, session, offer_id, actor_id, reason):  # noqa: ANN001, ANN201
        self.p4.append((offer_id, reason))
        return [stubs.Recipient(r, "MATCHED_OFFER_CANCELLED", {"reason": reason}, ("OFFER", offer_id)) for r in self.recipients[:1]]

    def matching(self, session, offer_id):  # noqa: ANN001, ANN201
        self.p8.append(offer_id)


@pytest.fixture
def matching(monkeypatch) -> RecordingP2:  # noqa: ANN001
    rec = RecordingP2()
    monkeypatch.setattr(stubs, "cancel_open_proposals_for_offer", rec.cancel_open)
    monkeypatch.setattr(stubs, "cancel_confirmed_match_for_offer", rec.cancel_match)
    monkeypatch.setattr(stubs, "request_matching_for_offer", rec.matching)
    return rec


def draft_source(session, owner_id: uuid.UUID) -> uuid.UUID:  # noqa: ANN001
    """A real extraction for a test Draft's ai_source_id (2.3 links Drafts to it with a foreign key)."""
    from app.modules.aidie.models import AiExtraction

    e = AiExtraction(owner_id=owner_id, client_request_id=uuid.uuid4(), description_text="test description", status="COMPLETED")
    session.add(e)
    session.flush()
    return e.id
