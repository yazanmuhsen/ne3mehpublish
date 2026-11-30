"""Fixtures for module 2.13: completed donations through the real 2.5 → 2.6 → 2.7 flow (as in 2.10)."""

from __future__ import annotations

import uuid
from typing import Any

from fastapi.testclient import TestClient

from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, donor2, propose, reset_matching_state  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick
from tests.itr.conftest import complete, donation

CLOTHING = {"offer": {"item_name": "Jackets", "category": "CLOTHING", "quantity": "10", "unit": "PIECES", "expiry_date": None},
            "request": {"item_name": "Jackets", "category": "CLOTHING", "quantity": "10", "unit": "PIECES"}}


def completed(client: TestClient, donor, charity, received: str = "20", note: str | None = None, **over: Any) -> str:  # noqa: ANN001
    """A COMPLETED donation (20 kg rice by default); returns its id."""
    did = donation(client, donor, charity, **over)
    complete(client, donor, charity, did, received, note=note)
    return did


def by_charity(**over: Any) -> dict[str, Any]:
    body = {"client_request_id": str(uuid.uuid4()), "overall_rating": 5, "quality_rating": 4, "condition_rating": 5, "freshness_rating": 4,
            "quantity_matched": True, "comment": "Well packed."}
    body.update(over)
    return {k: v for k, v in body.items() if v is not ...}


def by_donor(**over: Any) -> dict[str, Any]:
    body = {"client_request_id": str(uuid.uuid4()), "overall_rating": 4, "communication_rating": 5, "coordination_rating": 4,
            "punctuality_rating": 3, "comment": None}
    body.update(over)
    return {k: v for k, v in body.items() if v is not ...}


def review(client: TestClient, headers: dict[str, str], did: str, body: dict[str, Any]):  # noqa: ANN201
    r = client.post(f"/api/v1/donations/{did}/reviews", headers=headers, json=body)
    tick()
    return r


def field(r) -> tuple[str, str]:  # noqa: ANN001
    f = r.json()["error"]["fields"][0]
    return f["field"], f["code"]
