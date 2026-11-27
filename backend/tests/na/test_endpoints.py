"""Endpoints N1–N4 (FR-NA-05, PFR-NA-01, GR-02, GR-08, GR-13, Q-15)."""

from __future__ import annotations

import uuid

from sqlalchemy import select

from app.core.auth.models import AccountStatus, Role
from app.core.db import new_session, unit_of_work
from app.modules.na import EventCode, notify
from app.modules.na.models import DeviceToken, Notification
from app.modules.ovam.jobs import housekeeping as ovam_housekeeping
from tests.conftest import login, make_account


def _code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def _notify(account_id, event=EventCode.NEW_MESSAGE, n: int = 1) -> None:  # noqa: ANN001
    with unit_of_work() as uow:
        for i in range(n):
            notify(uow.session, [account_id], event, {"i": i}, ("MATCH", uuid.uuid4()))


def _tokens() -> list[DeviceToken]:
    with new_session() as s:
        return list(s.execute(select(DeviceToken)).scalars())


# ---- N2 list --------------------------------------------------------------------------------------------------


def test_fr_na_05_list_newest_first_with_unread_count(client, fixed_clock):
    acc = make_account()
    h = login(client, acc)
    for event in (EventCode.MATCH_PROPOSED, EventCode.MATCH_CONFIRMED, EventCode.NEW_MESSAGE):
        _notify(acc.id, event)
        fixed_clock.advance(minutes=1)
    r = client.get("/api/v1/notifications", headers=h)
    assert r.status_code == 200
    body = r.json()
    assert [i["event_code"] for i in body["items"]] == ["NEW_MESSAGE", "MATCH_CONFIRMED", "MATCH_PROPOSED"]
    assert (body["page"], body["page_size"], body["total"], body["unread_count"]) == (1, 20, 3, 3)
    item = body["items"][0]
    assert set(item) == {"id", "event_code", "params", "target_type", "target_id", "read", "created_at"}
    assert item["read"] is False and item["target_type"] == "MATCH"


def test_gr_13_twenty_per_page(client):
    acc = make_account()
    h = login(client, acc)
    _notify(acc.id, n=25)
    p1 = client.get("/api/v1/notifications", headers=h).json()
    p2 = client.get("/api/v1/notifications?page=2", headers=h).json()
    assert (len(p1["items"]), len(p2["items"]), p1["total"], p2["unread_count"]) == (20, 5, 25, 25)
    assert not {i["id"] for i in p1["items"]} & {i["id"] for i in p2["items"]}
    r = client.get("/api/v1/notifications?page=0", headers=h)
    assert r.status_code == 400 and r.json()["error"]["fields"][0]["field"] == "page"


def test_fr_na_05_unread_only_and_own_rows_only(client):
    a, b = make_account(), make_account()
    _notify(a.id, n=2)
    _notify(b.id, n=3)
    h = login(client, a)
    first = client.get("/api/v1/notifications", headers=h).json()["items"][0]["id"]
    client.post(f"/api/v1/notifications/{first}/read", headers=h)
    body = client.get("/api/v1/notifications?unread_only=true", headers=h).json()
    assert body["total"] == 1 and body["unread_count"] == 1 and first not in [i["id"] for i in body["items"]]


def test_gr_02_center_status_gates(client):
    for status in (AccountStatus.PENDING, AccountStatus.REJECTED, AccountStatus.APPROVED):
        assert client.get("/api/v1/notifications", headers=login(client, make_account(status=status))).status_code == 200
    assert client.get("/api/v1/notifications", headers=login(client, make_account(role=Role.ADMIN))).status_code == 200
    assert _code(client.get("/api/v1/notifications")) == "UNAUTHENTICATED"


# ---- N3 / N4 -------------------------------------------------------------------------------------------------


def test_fr_na_05_mark_read_recipient_only_and_idempotent(client):
    a, b = make_account(), make_account()
    _notify(a.id)
    ha, hb = login(client, a), login(client, b)
    nid = client.get("/api/v1/notifications", headers=ha).json()["items"][0]["id"]
    r = client.post(f"/api/v1/notifications/{nid}/read", headers=hb)
    assert r.status_code == 404 and _code(r) == "NOT_FOUND"  # GR-02: never 403
    assert client.post(f"/api/v1/notifications/{uuid.uuid4()}/read", headers=ha).status_code == 404
    assert client.post(f"/api/v1/notifications/{nid}/read", headers=ha).status_code == 204
    with new_session() as s:
        first_read = s.get(Notification, uuid.UUID(nid)).read_at
    assert client.post(f"/api/v1/notifications/{nid}/read", headers=ha).status_code == 204
    with new_session() as s:
        assert s.get(Notification, uuid.UUID(nid)).read_at == first_read  # GR-08: no change
    assert client.post("/api/v1/notifications/not-a-uuid/read", headers=ha).status_code == 400


def test_fr_na_05_mark_all_read_only_the_callers(client, fixed_clock):
    a, b = make_account(), make_account()
    _notify(a.id, n=3)
    _notify(b.id, n=2)
    ha = login(client, a)
    assert client.post("/api/v1/notifications/read-all", headers=ha).status_code == 204
    assert client.get("/api/v1/notifications", headers=ha).json()["unread_count"] == 0
    assert client.get("/api/v1/notifications", headers=login(client, b)).json()["unread_count"] == 2
    fixed_clock.advance(seconds=1)
    _notify(a.id)  # arrives after read-all → unread
    assert client.get("/api/v1/notifications", headers=ha).json()["unread_count"] == 1


# ---- N1 device tokens (PFR-NA-01, Q-15) ---------------------------------------------------------------------------


def test_pfr_na_01_register_device_idempotent_several_per_account(client):
    acc = make_account()
    h = login(client, acc)
    for token in ("token-one-123456", "token-one-123456", "token-two-123456"):
        assert client.post("/api/v1/me/device-tokens", headers=h, json={"token": token, "platform": "ANDROID"}).status_code == 204
    tokens = _tokens()
    assert sorted(t.token for t in tokens) == ["token-one-123456", "token-two-123456"]
    assert all(t.account_id == acc.id and t.session_id is not None for t in tokens)


def test_pfr_na_01_device_token_validation(client):
    h = login(client, make_account())
    r = client.post("/api/v1/me/device-tokens", headers=h, json={"token": "short", "platform": "WINDOWS"})
    assert r.status_code == 400
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("token", "LENGTH_INVALID"), ("platform", "INVALID_FORMAT")}
    r = client.post("/api/v1/me/device-tokens", headers=h, json={"platform": "IOS"})
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("token", "FIELD_REQUIRED")}
    long_token = "x" * 4096
    assert client.post("/api/v1/me/device-tokens", headers=h, json={"token": long_token, "platform": "IOS"}).status_code == 204
    assert client.post("/api/v1/me/device-tokens", headers=h, json={"token": long_token + "y", "platform": "IOS"}).status_code == 400


def test_q_15_token_moves_to_the_account_that_registers_it(client):
    a, b = make_account(), make_account()
    client.post("/api/v1/me/device-tokens", headers=login(client, a), json={"token": "shared-phone-1", "platform": "ANDROID"})
    client.post("/api/v1/me/device-tokens", headers=login(client, b), json={"token": "shared-phone-1", "platform": "IOS"})
    [t] = _tokens()
    assert (t.account_id, t.platform) == (b.id, "IOS")


def test_q_15_logout_removes_only_that_sessions_token(client):
    acc = make_account()
    h1, h2 = login(client, acc), login(client, acc)
    client.post("/api/v1/me/device-tokens", headers=h1, json={"token": "phone-a-12345", "platform": "ANDROID"})
    client.post("/api/v1/me/device-tokens", headers=h2, json={"token": "phone-b-12345", "platform": "ANDROID"})
    assert client.post("/api/v1/auth/logout", headers=h1).status_code == 204
    assert [t.token for t in _tokens()] == ["phone-b-12345"]


def test_q_15_idle_expiry_keeps_the_token(client, fixed_clock):
    acc = make_account()
    h = login(client, acc)
    client.post("/api/v1/me/device-tokens", headers=h, json={"token": "phone-idle-1234", "platform": "ANDROID"})
    fixed_clock.advance(minutes=31)
    assert _code(client.get("/api/v1/me", headers=h)) == "SESSION_EXPIRED"
    fixed_clock.advance(minutes=31)  # 2.1 keeps an ended session for the idle limit, then purges it
    ovam_housekeeping()
    [t] = _tokens()
    assert t.account_id == acc.id and t.session_id is None  # still registered: pushes keep arriving


def test_gr_02_device_tokens_need_a_session(client):
    r = client.post("/api/v1/me/device-tokens", json={"token": "token-no-session", "platform": "ANDROID"})
    assert r.status_code == 401 and _tokens() == []
    for status in (AccountStatus.PENDING, AccountStatus.REJECTED):
        h = login(client, make_account(status=status))
        assert client.post("/api/v1/me/device-tokens", headers=h, json={"token": f"tok-{status}-1234", "platform": "IOS"}).status_code == 204
