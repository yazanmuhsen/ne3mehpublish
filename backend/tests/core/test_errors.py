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


class _Item(BaseModel):
    quantity: int = Field(ge=1)
    end_time: str = Field(min_length=5, max_length=5)


class _Items(BaseModel):
    collection_windows: list[_Item]


@pytest.fixture(scope="module")
def err_client(app) -> TestClient:  # noqa: ANN001
    from fastapi import APIRouter

    r = APIRouter(prefix="/api/v1/_err")

    @r.post("/validate")
    def validate(body: _Body) -> dict[str, bool]:
        return {"ok": True}

    @r.post("/items")
    def items(body: _Items) -> dict[str, bool]:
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
        ("name", "LENGTH_INVALID"), ("reason", "LENGTH_INVALID"), ("count", "VALUE_OUT_OF_RANGE"),
    }


def test_gr_04_missing_fields_required(err_client):
    r = err_client.post("/api/v1/_err/validate", json={"name": "abc"})
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("reason", "FIELD_REQUIRED"), ("count", "FIELD_REQUIRED")}


def test_gr_14_reason_trimmed_and_limited(err_client):
    ok = err_client.post("/api/v1/_err/validate", json={"name": "abc", "reason": "  fine  ", "count": 1})
    assert ok.status_code == 200
    long = err_client.post("/api/v1/_err/validate", json={"name": "abc", "reason": "x" * 501, "count": 1})
    assert long.json()["error"]["fields"] == [{"field": "reason", "code": "LENGTH_INVALID"}]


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


# ---- Q-04: field codes and paths (SD openapi.yaml FieldError) ------------------------------------

def test_gr_04_wrong_type_is_invalid_format(err_client):
    r = err_client.post("/api/v1/_err/validate", json={"name": "abc", "reason": "ok", "count": "many"})
    assert r.json()["error"]["fields"] == [{"field": "count", "code": "INVALID_FORMAT"}]


def test_gr_04_field_paths_use_list_indexes(err_client):
    body = {"collection_windows": [{"quantity": 1, "end_time": "10:00"}, {"quantity": 0, "end_time": "1"}]}
    r = err_client.post("/api/v1/_err/items", json=body)
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {
        ("collection_windows[1].quantity", "VALUE_OUT_OF_RANGE"),
        ("collection_windows[1].end_time", "LENGTH_INVALID"),
    }


# ---- Q-10: JSON bodies are at most 64 KB (SD §13.4) -> 400 VALIDATION_ERROR ---------------------

def _body_of_size(size: int) -> bytes:
    prefix, suffix = b'{"name": "abc", "count": 1, "reason": "', b'"}'
    return prefix + b"x" * (size - len(prefix) - len(suffix)) + suffix


def test_sd_13_4_json_body_of_exactly_64_kb_is_read(err_client):
    r = err_client.post("/api/v1/_err/validate", content=_body_of_size(64 * 1024),
                        headers={"content-type": "application/json"})
    # It reached validation: the 64 KB reason is too long for the 500-character field.
    assert r.json()["error"]["fields"] == [{"field": "reason", "code": "LENGTH_INVALID"}]


def test_sd_13_4_json_body_over_64_kb_refused(err_client):
    r = err_client.post("/api/v1/_err/validate", content=_body_of_size(64 * 1024 + 1),
                        headers={"content-type": "application/json"})
    assert r.status_code == 400
    assert r.json() == {"error": {"code": "VALIDATION_ERROR", "message": "Some fields are invalid."}}


def test_sd_13_4_limit_counts_streamed_bodies_without_content_length(err_client):
    def chunks():
        for _ in range(70):
            yield b"x" * 1024

    r = err_client.post("/api/v1/_err/validate", content=chunks(), headers={"content-type": "application/json"})
    assert r.status_code == 400 and r.json()["error"]["code"] == "VALIDATION_ERROR"
