"""Fixtures for module 2.7: a confirmed donation (2.6 fixture) with an agreed arrangement tomorrow 10:30 Amman."""

from __future__ import annotations

from typing import Any

import pytest
from fastapi.testclient import TestClient

from tests.aidm.conftest import admin, ai, charity, charity2, d, donor, reset_matching_state  # noqa: F401 (fixtures)
from tests.cnm.conftest import tick
from tests.dcc.conftest import donation, notes, proposal  # noqa: F401 (fixtures)


@pytest.fixture
def agreed(client: TestClient, donor, charity, donation) -> dict[str, Any]:  # noqa: ANN001, F811
    did = donation["id"]
    r = client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=donor[1], json=proposal())
    assert r.status_code == 200, r.text
    tick()
    r = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    assert r.status_code == 200, r.text
    tick()
    return donation


def confirm(client: TestClient, headers, did: str, **body: Any):  # noqa: ANN001, ANN201
    tick()
    return client.post(f"/api/v1/donations/{did}/confirmations", headers=headers, json=body)
