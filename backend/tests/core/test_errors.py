"""GR-04 error format, validation -> fields, framework errors, 500/503 without changes."""

from __future__ import annotations

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from pydantic import BaseModel, Field
from sqlalchemy.exc import OperationalError

from app.core.errors import AppError, ErrorCode, register_error_codes
from app.core.schemas import Reason


class _Body(BaseModel):
    name: str = Field(min_length=2, max_length=5)
    reason: Reason
    count: int = Field(ge=1)


@pytest.fixture(scope="module")
def err_client(app) -> TestClient:  # noqa: ANN001
    from fastapi import APIRouter

    r = APIRouter(prefix="/api/v1/_err")

    @r.post("/validate")
    def validate(body: _Body) -> dict[str, bool]:
        return {"ok": True}

    @r.get("/state")
    def state() -> None:
        raise AppError(ErrorCode.INVALID_STATUS, current_status="EXPIRED")

    @r.get("/boom")
    def boom() -> None:
        raise RuntimeError("secret internal detail")

    @r.get("/db-down")
    def db_down() -> None:
        raise OperationalError("SELECT 1", {}, Exception("connection refused"))

    app.include_router(r)
    return TestClient(app, raise_server_exceptions=False)


def test_gr_04_error_body_shape(err_client):
    r = err_client.get("/api/v1/_err/state")
    assert r.status_code == 409
    assert r.headers["content-type"].startswith("application/json")
    assert r.json() == {"error": {"code": "INVALID_STATUS", "message": "Not allowed in the current status.", "current_status": "EXPIRED"}}


def test_gr_04_validation_errors_listed_in_fields(err_client):
    r = err_client.post("/api/v1/_err/validate", json={"name": "x", "reason": "   ", "count": 0})
    assert r.status_code == 400
    err = r.json()["error"]
    assert err["code"] == "VALIDATION_ERROR"
    assert {(f["field"], f["code"]) for f in err["fields"]} == {
        ("name", "TOO_SHORT"), ("reason", "TOO_SHORT"), ("count", "OUT_OF_RANGE"),
    }


def test_gr_04_missing_fields_required(err_client):
    r = err_client.post("/api/v1/_err/validate", json={"name": "abc"})
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("reason", "REQUIRED"), ("count", "REQUIRED")}


def test_gr_14_reason_trimmed_and_limited(err_client):
    ok = err_client.post("/api/v1/_err/validate", json={"name": "abc", "reason": "  fine  ", "count": 1})
    assert ok.status_code == 200
    long = err_client.post("/api/v1/_err/validate", json={"name": "abc", "reason": "x" * 501, "count": 1})
    assert long.json()["error"]["fields"] == [{"field": "reason", "code": "TOO_LONG"}]


def test_gr_04_unknown_route_and_method_not_found(client):
    assert client.get("/api/v1/does-not-exist").json()["error"]["code"] == "NOT_FOUND"
    assert client.delete("/api/v1/health").json()["error"]["code"] == "NOT_FOUND"


def test_gr_04_unexpected_error_is_server_error_without_details(err_client):
    r = err_client.get("/api/v1/_err/boom")
    assert r.status_code == 500 and r.json()["error"]["code"] == "SERVER_ERROR"
    assert "secret" not in r.text
    assert r.headers.get("x-request-id")


def test_gr_04_database_down_is_service_unavailable(err_client):
    r = err_client.get("/api/v1/_err/db-down")
    assert r.status_code == 503 and r.json()["error"]["code"] == "SERVICE_UNAVAILABLE"


def test_gr_04_request_id_echoed(client):
    r = client.get("/api/v1/health", headers={"X-Request-ID": "abc123"})
    assert r.headers["x-request-id"] == "abc123"


def test_gr_04_unregistered_codes_refused():
    with pytest.raises(ValueError):
        AppError("MADE_UP_CODE")
    register_error_codes({"OFFER_CHANGED": 409})
    assert AppError("OFFER_CHANGED", current_version=3).body()["error"]["current_version"] == 3
    with pytest.raises(ValueError):
        register_error_codes({"OFFER_CHANGED": 400})
