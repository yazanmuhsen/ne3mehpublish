"""Fixtures for module 2.5 tests. The core clock is fixed at 2026-11-21 09:00 UTC = 12:00 in Amman.

Offers and requests are created through the 2.2 / 2.4 endpoints; runs are processed by calling the
engine directly (no worker); the AI is a scripted fake.
"""

from __future__ import annotations

import uuid
from datetime import date, timedelta
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select, text, update

from app.core.ai.interface import AiError, AiFailure, ExplainRequest, Explanation, ExplanationSource, SameTypeAnswer, SameTypePair, SSource
from app.core.auth.models import Category as OrgCategory
from app.core.db import get_engine, new_session, unit_of_work
from app.modules.aidm import engine, explain
from app.modules.aidm import internal as I
from app.modules.aidm.models import DeferredPair, DonationMatch, MatchingRun, MatchStatusLog, RunKind
from app.modules.dcm.models import Offer
from tests.cnm.conftest import create as create_request_api
from tests.cnm.conftest import tick
from tests.conftest import login, make_account
from tests.dcm.conftest import create as create_offer_api

TODAY = date(2026, 11, 21)


def d(n: int) -> str:
    return (TODAY + timedelta(days=n)).isoformat()


class FakeAi:
    """same_type: mode 'same' / 'different' / 'down' / 'invalid', or per item-name overrides.
    explain: returns `explanation` (template by default)."""

    def __init__(self) -> None:
        self.mode = "same"
        self.by_name: dict[str, str] = {}
        self.calls: list[list[SameTypePair]] = []
        self.explanation = Explanation(source=ExplanationSource.TEMPLATE)
        self.explain_calls: list[ExplainRequest] = []

    def extract(self, request):  # noqa: ANN001, ANN201
        raise AiError(AiFailure.AI_UNAVAILABLE)

    def same_type(self, pairs: list[SameTypePair]) -> dict[str, SameTypeAnswer]:
        self.calls.append(list(pairs))
        if self.mode == "down":
            raise AiError(AiFailure.AI_UNAVAILABLE, "fake down")
        out = {}
        for p in pairs:
            mode = self.by_name.get(p.request_item_name, self.mode)
            if mode == "invalid":
                out[p.pair_key] = SameTypeAnswer(same_type=None, source=SSource.FALLBACK)
            else:
                out[p.pair_key] = SameTypeAnswer(same_type=mode == "same", source=SSource.AI, reason=f"{p.offer_item_name} vs {p.request_item_name}")
        return out

    def explain(self, request: ExplainRequest) -> Explanation:
        self.explain_calls.append(request)
        return self.explanation


@pytest.fixture
def ai(monkeypatch: pytest.MonkeyPatch) -> FakeAi:
    fake = FakeAi()
    monkeypatch.setattr(engine, "get_ai", lambda: fake)
    monkeypatch.setattr(explain, "get_ai", lambda: fake)
    return fake


@pytest.fixture(autouse=True)
def reset_matching_state() -> Any:
    """matching_settings and matching_retry_state are kept between tests: restore the §6 defaults."""
    yield
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE matching_settings SET version = 1, weight_s = 30, weight_q = 20, weight_l = 20, weight_a = 15, "
                          "weight_u = 15, near_distance_km = 10, max_distance_km = 50, min_handoff_overlap_minutes = 30, "
                          "min_match_score = 50, proposal_response_hours = 24 WHERE id = 1"))
        conn.execute(text("UPDATE matching_retry_state SET ai_available = true, wait_step = 0, next_check_at = NULL, "
                          "last_check_at = NULL, down_since = NULL WHERE id = 1"))


@pytest.fixture
def donor(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.BUSINESS, name="Jasmine Restaurant")
    return acc, login(client, acc)


@pytest.fixture
def donor2(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.BUSINESS, name="Green Market")
    return acc, login(client, acc)


@pytest.fixture
def charity(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.CHARITY, name="Al-Khair Charity")
    return acc, login(client, acc)


@pytest.fixture
def charity2(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    acc = make_account(category=OrgCategory.CHARITY, name="Hope Society")
    return acc, login(client, acc)


@pytest.fixture
def admin(client: TestClient, fixed_clock):  # noqa: ANN001, ANN201
    from app.core.auth.models import Role

    acc = make_account(role=Role.ADMIN, name="Admin One")
    return acc, login(client, acc)


WINDOW = [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}]


def offer(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    """20 kg rice at (31.95, 35.92), 3 days, one window tomorrow 10–12."""
    body: dict[str, Any] = {
        "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "20", "unit": "KG", "expiry_date": d(30),
        "availability_start": d(0), "availability_end": d(3),
        "handling": {"refrigerated": None, "sealed_packaging": True, "fits_passenger_car": True},
        "pickup_latitude": 31.95, "pickup_longitude": 35.92, "collection_windows": WINDOW,
    }
    body.update(over)
    tick()
    return create_offer_api(client, headers, **body)


def request(client: TestClient, headers: dict[str, str], **over: Any) -> dict[str, Any]:
    """30 kg rice at (31.95, 35.92) by default (0 km), window tomorrow 10–12."""
    body: dict[str, Any] = {"item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "30", "unit": "KG", "urgency": "LOW",
                            "open_until": d(3), "latitude": 31.95, "longitude": 35.92, "collection_windows": WINDOW}
    body.update(over)
    return create_request_api(client, headers, **body)


def queue(kind: RunKind, target: Any) -> None:
    with unit_of_work() as uow:
        I.request_matching(uow.session, kind, uuid.UUID(str(target)))


def run_all(limit: int = 50) -> int:
    """Process every queued run (as the worker would), then the explanations."""
    n = 0
    while n < limit and engine.run_once():
        n += 1
    explain.explain_pending(limit=100)
    return n


def match_for(offer_id: Any, request_id: Any) -> DonationMatch | None:
    with new_session() as s:
        return s.execute(select(DonationMatch).where(DonationMatch.offer_id == uuid.UUID(str(offer_id)),
                                                     DonationMatch.request_id == uuid.UUID(str(request_id)))
                         .order_by(DonationMatch.created_at.desc())).scalars().first()


def all_matches() -> list[DonationMatch]:
    with new_session() as s:
        return list(s.execute(select(DonationMatch).order_by(DonationMatch.created_at)).scalars())


def deferred() -> list[DeferredPair]:
    with new_session() as s:
        return list(s.execute(select(DeferredPair).order_by(DeferredPair.created_at)).scalars())


def runs() -> list[MatchingRun]:
    with new_session() as s:
        return list(s.execute(select(MatchingRun).order_by(MatchingRun.created_at)).scalars())


def logs(match_id: Any) -> list[MatchStatusLog]:
    with new_session() as s:
        return list(s.execute(select(MatchStatusLog).where(MatchStatusLog.match_id == uuid.UUID(str(match_id)))
                              .order_by(MatchStatusLog.created_at, MatchStatusLog.id)).scalars())


def set_settings(**values: Any) -> None:
    with unit_of_work() as uow:
        from app.core.settings import MatchingSettings

        uow.session.execute(update(MatchingSettings).where(MatchingSettings.id == 1).values(**values))


def propose(client: TestClient, donor: Any, charity: Any, **over: Any) -> tuple[dict, dict, DonationMatch]:
    """An offer and a request in range, one run → one PENDING proposal."""
    o = offer(client, donor[1], **over.pop("offer", {}))
    r = request(client, charity[1], **over.pop("request", {}))
    queue(RunKind.OFFER, o["id"])
    run_all()
    m = match_for(o["id"], r["id"])
    assert m is not None, "no proposal"
    return o, r, m


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def offer_status(offer_id: Any) -> str:
    with new_session() as s:
        return s.get(Offer, uuid.UUID(str(offer_id))).status
