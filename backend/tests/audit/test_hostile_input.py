"""Audit 2026-12: hostile input must be answered as invalid input, never as a server failure,
and a failed database statement must not write personal data into the log (NFR-SEC-06, GR-04).

BUG-005: a NUL character in any text made PostgreSQL refuse the statement and the API answered
500 SERVER_ERROR, also on the public log-in and password-reset endpoints.
BUG-006: on any failed statement the error log contained the statement's values (emails, names,
password hashes).
"""

from __future__ import annotations

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from app.core.db import get_engine
from app.core.auth.models import Category as OrgCategory
from tests.conftest import login, make_account
from tests.dcm.conftest import offer_body

NUL = "\u0000"


def _invalid(r) -> None:  # noqa: ANN001
    assert r.status_code == 400, r.text
    assert r.json()["error"]["code"] == "VALIDATION_ERROR"


def test_audit_bug_005_nul_character_at_log_in_is_invalid_input_not_a_server_error(client: TestClient) -> None:
    _invalid(client.post("/api/v1/auth/login", json={"email": f"a{NUL}@test.example", "password": "Whatever-123"}))


def test_audit_bug_005_nul_character_in_a_reset_request_is_invalid_input(client: TestClient) -> None:
    _invalid(client.post("/api/v1/auth/password-reset/request", json={"email": f"a{NUL}@test.example"}))


@pytest.mark.parametrize("field", ["item_name", "notes", "pickup_address_text"])
def test_audit_bug_005_nul_character_in_offer_text_is_invalid_input(client: TestClient, fixed_clock, field: str) -> None:  # noqa: ANN001
    donor = make_account(category=OrgCategory.BUSINESS)
    headers = login(client, donor)
    _invalid(client.post("/api/v1/offers", headers=headers, json=offer_body(**{field: f"Rice{NUL}meals"})))
    # nothing was stored, and the account keeps working afterwards
    assert client.get("/api/v1/offers/mine", headers=headers).json()["items"] == []


def test_audit_bug_006_a_failed_statement_does_not_put_its_values_in_the_error_text() -> None:
    secret = "private-person@test.example"
    with get_engine().connect() as conn, pytest.raises(DBAPIError) as failure:
        # division by zero: the database's own message names no value, so any value in the error
        # text could only come from the list of statement values that used to be appended to it
        conn.execute(text("SELECT 1 / CAST(:zero AS integer), :value"), {"zero": 0, "value": secret})
    assert secret not in str(failure.value)
    assert "hidden" in str(failure.value)


# BUG-008: an absurdly large page number overflowed the database's row offset → 500.


@pytest.mark.parametrize("path", ["/offers/mine", "/notifications", "/donations"])
def test_audit_bug_008_an_absurd_page_number_is_invalid_input_not_a_server_error(client: TestClient, path: str) -> None:
    headers = login(client, make_account(category=OrgCategory.BUSINESS))
    r = client.get(f"/api/v1{path}?page=999999999999999999999", headers=headers)
    _invalid(r)
    assert {"field": "page", "code": "VALUE_OUT_OF_RANGE"} in r.json()["error"]["fields"]
    assert client.get(f"/api/v1{path}?page=5000", headers=headers).status_code == 200  # far past the end: empty page
