"""Fixtures for module 2.3 tests. The core clock is fixed at 2026-11-21 09:00 UTC = 12:00 in Amman.

`fake_ai` replaces the provider the worker uses: it records every request and answers with a
scripted ExtractResult, raises an AiError, or sleeps past the time limit.
"""

from __future__ import annotations

import time
import uuid
from decimal import Decimal
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.core.ai.interface import AiError, AiFailure, ExtractedItem, ExtractRequest, ExtractResult
from app.core.auth.models import Category as OrgCategory
from app.modules.aidie import jobs
from tests.conftest import login, make_account

DEMO = "20 kg rice and 3 boxes of milk expiring 2026-12-01"


def item(name: str | None, quantity: Any = None, unit: str | None = None, category: str | None = None, expiry: str | None = None,
         notes: str | None = None, ambiguous: tuple[str, ...] = ()) -> ExtractedItem:
    q = None if quantity is None else Decimal(str(quantity))
    return ExtractedItem(name=name, quantity=q, unit=unit, category=category, expiry_date=expiry, notes=notes, ambiguous_fields=ambiguous)


DEMO_RESULT = ExtractResult(items=(
    item("rice", 20, "KG", "PACKAGED_FOOD"),
    item("milk", 3, "BOXES", "PACKAGED_FOOD", "2026-12-01"),
))


class FakeAi:
    def __init__(self) -> None:
        self.requests: list[ExtractRequest] = []
        self.answer: ExtractResult | AiFailure = DEMO_RESULT
        self.sleep = 0.0

    def extract(self, request: ExtractRequest) -> ExtractResult:
        self.requests.append(request)
        if self.sleep:
            time.sleep(self.sleep)
        if isinstance(self.answer, AiFailure):
            raise AiError(self.answer, "scripted")
        return self.answer


@pytest.fixture
def fake_ai(monkeypatch) -> FakeAi:  # noqa: ANN001
    ai = FakeAi()
    monkeypatch.setattr(jobs, "get_ai", lambda: ai)
    return ai


def run_worker() -> int:
    """Everything the worker would do now (the poller is called until it finds nothing)."""
    done = 0
    while jobs.extraction_poller():
        done += 1
    return done


@pytest.fixture
def donor(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201 — every 2.3 test runs on the fixed clock
    acc = make_account(category=OrgCategory.BUSINESS, name="Jasmine Restaurant")
    return acc, login(client, acc)


def submit(client: TestClient, headers: dict[str, str], text: str = DEMO, crid: str | None = None):  # noqa: ANN201
    return client.post("/api/v1/ai-extractions", headers=headers, json={"client_request_id": crid or str(uuid.uuid4()), "description": text})


def extracted(client: TestClient, headers: dict[str, str], text: str = DEMO) -> dict[str, Any]:
    """Submit and let the worker finish; returns the extraction detail."""
    r = submit(client, headers, text)
    assert r.status_code == 202, r.text
    run_worker()
    return client.get(f"/api/v1/ai-extractions/{r.json()['extraction']['id']}", headers=headers).json()


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def fields(r) -> set[tuple[str, str]]:  # noqa: ANN001
    return {(f["field"], f["code"]) for f in r.json()["error"].get("fields") or []}
