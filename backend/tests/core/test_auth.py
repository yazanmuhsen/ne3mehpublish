"""Login, logout, idle expiry, refused statuses, language (FR-OVAM-04 part, GR-01, GR-03, NFR-SEC-04/07, FR-BIA-03)."""

from __future__ import annotations

import hashlib

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError

from app.core.auth.models import Account, AccountStatus, AuthSession, Role
from app.core.db import new_session, unit_of_work
from tests.conftest import TEST_PASSWORD, login, make_account, set_status


def _code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def _sessions(account_id):  # noqa: ANN001, ANN202
    with new_session() as s:
        return list(s.execute(select(AuthSession).where(AuthSession.account_id == account_id)).scalars())


# ---- login ------------------------------------------------------------------------------------------

def test_fr_ovam_04_login_returns_token_and_account(client):
    acc = make_account(language="EN")
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD})
    assert r.status_code == 200
    body = r.json()
    assert body["account"]["id"] == str(acc.id) and body["account"]["status"] == "APPROVED"
    assert body["account"]["org_type"] == "DONATOR" and len(body["session"]["token"]) >= 40


def test_nfr_sec_07_token_stored_only_as_sha256(client):
    acc = make_account()
    token = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD}).json()["session"]["token"]
    [session] = _sessions(acc.id)
    assert session.token_hash == hashlib.sha256(token.encode()).hexdigest()
    assert token not in session.token_hash


def test_fr_ovam_04_unknown_email_and_wrong_password_same_answer(client):
    acc = make_account()
    wrong = client.post("/api/v1/auth/login", json={"email": acc.email, "password": "Wrong-pass-1"})
    unknown = client.post("/api/v1/auth/login", json={"email": "nobody@test.example", "password": "Wrong-pass-1"})
    assert wrong.status_code == unknown.status_code == 401
    assert wrong.json() == unknown.json()
    assert _code(wrong) == "INVALID_CREDENTIALS"
    assert _sessions(acc.id) == []


def test_pfr_ovam_01_3_email_case_insensitive(client):
    acc = make_account()
    r = client.post("/api/v1/auth/login", json={"email": "  " + acc.email.upper() + " ", "password": TEST_PASSWORD})
    assert r.status_code == 200


def test_pfr_ovam_01_3_email_unique_and_stored_lowercase():
    acc = make_account()
    for email in (acc.email, acc.email.upper()):
        try:
            make_account(email=email)
            raise AssertionError(f"duplicate or upper-case email accepted: {email}")
        except IntegrityError:
            pass


def test_gr_01_suspended_refused_at_login(client):
    acc = make_account(status=AccountStatus.SUSPENDED)
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD})
    assert r.status_code == 403 and _code(r) == "ACCOUNT_SUSPENDED"
    assert _sessions(acc.id) == []


def test_gr_01_deactivated_refused_at_login(client):
    acc = make_account(status=AccountStatus.DEACTIVATED)
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD})
    assert r.status_code == 403 and _code(r) == "ACCOUNT_DEACTIVATED"


def test_gr_01_suspended_with_wrong_password_reveals_nothing(client):
    acc = make_account(status=AccountStatus.SUSPENDED)
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": "Wrong-pass-1"})
    assert _code(r) == "INVALID_CREDENTIALS"


def test_gr_01_pending_logs_in_and_sees_status(client):
    """FR-OVAM-01: new accounts are logged in and shown 'under review'."""
    h = login(client, make_account(status=AccountStatus.PENDING))
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 200 and r.json()["account"]["status"] == "PENDING"


def test_fr_ovam_04_admin_login_routes_as_admin(client):
    h = login(client, make_account(role=Role.ADMIN))
    me = client.get("/api/v1/me", headers=h).json()["account"]
    assert me["role"] == "ADMIN" and me["status"] == "APPROVED" and me["org_type"] is None


# ---- suspended / deactivated while logged in (GR-03) ----------------------------------------------------------

def test_ac_ovam_38_suspended_next_request_refused_and_session_ended(client):
    acc = make_account()
    h = login(client, acc)
    assert client.get("/api/v1/me", headers=h).status_code == 200
    set_status(acc.id, AccountStatus.SUSPENDED)
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 403 and _code(r) == "ACCOUNT_SUSPENDED"
    [session] = _sessions(acc.id)
    assert session.ended_at is not None and session.end_reason == "ACCOUNT_SUSPENDED"
    # Reactivation does not revive the ended session: the app is on the login screen.
    set_status(acc.id, AccountStatus.APPROVED)
    assert _code(client.get("/api/v1/me", headers=h)) == "UNAUTHENTICATED"


def test_gr_03_deactivated_next_request_refused(client):
    acc = make_account()
    h = login(client, acc)
    set_status(acc.id, AccountStatus.DEACTIVATED)
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 403 and _code(r) == "ACCOUNT_DEACTIVATED"


def test_gr_03_status_read_at_query_time(client):
    """Approval takes effect on the next request without logging in again (status never copied)."""
    acc = make_account(status=AccountStatus.PENDING)
    h = login(client, acc)
    assert _code(client.get("/api/v1/_test/org-approved", headers=h)) == "ACCOUNT_NOT_APPROVED"
    set_status(acc.id, AccountStatus.APPROVED)
    assert client.get("/api/v1/_test/org-approved", headers=h).status_code == 200


# ---- idle expiry (NFR-SEC-04, 30 min from settings) ------------------------------------------------------------

def test_nfr_sec_04_idle_30_minutes_exactly_still_valid(client, fixed_clock):
    h = login(client, make_account())
    fixed_clock.advance(minutes=30)
    assert client.get("/api/v1/me", headers=h).status_code == 200


def test_nfr_sec_04_idle_over_30_minutes_expires(client, fixed_clock):
    acc = make_account()
    h = login(client, acc)
    fixed_clock.advance(minutes=30, seconds=1)
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 401 and _code(r) == "SESSION_EXPIRED"
    [session] = _sessions(acc.id)
    assert session.end_reason == "IDLE"
    assert _code(client.get("/api/v1/me", headers=h)) == "UNAUTHENTICATED"


def test_nfr_sec_04_activity_slides_the_idle_window(client, fixed_clock):
    h = login(client, make_account())
    for _ in range(4):  # 4 × 20 min of activity = 80 min, never 30 idle
        fixed_clock.advance(minutes=20)
        assert client.get("/api/v1/me", headers=h).status_code == 200


# ---- logout -----------------------------------------------------------------------------------------------------

def test_fr_ovam_04_logout_ends_session(client):
    acc = make_account()
    h = login(client, acc)
    assert client.post("/api/v1/auth/logout", headers=h).status_code == 204
    assert _code(client.get("/api/v1/me", headers=h)) == "UNAUTHENTICATED"
    [session] = _sessions(acc.id)
    assert session.end_reason == "LOGOUT"


def test_fr_ovam_04_logout_ends_only_this_session(client):
    acc = make_account()
    h1, h2 = login(client, acc), login(client, acc)
    client.post("/api/v1/auth/logout", headers=h1)
    assert client.get("/api/v1/me", headers=h2).status_code == 200


# ---- language (FR-BIA-03) ---------------------------------------------------------------------------------------

def test_fr_bia_03_language_saved_to_account_and_applied_at_login(client):
    acc = make_account(language="AR")
    h = login(client, acc)
    r = client.put("/api/v1/me/language", headers=h, json={"preferred_language": "EN"})
    assert r.status_code == 204
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD})
    assert r.json()["account"]["preferred_language"] == "EN"


def test_fr_bia_03_pending_account_may_change_language(client):
    h = login(client, make_account(status=AccountStatus.PENDING))
    assert client.put("/api/v1/me/language", headers=h, json={"preferred_language": "EN"}).status_code == 204


def test_fr_bia_03_unsupported_language_rejected(client):
    h = login(client, make_account())
    r = client.put("/api/v1/me/language", headers=h, json={"preferred_language": "FR"})
    assert r.status_code == 400 and r.json()["error"]["fields"][0]["field"] == "preferred_language"


def test_gr_08_language_noop_changes_nothing(client):
    acc = make_account(language="AR")
    h = login(client, acc)
    with new_session() as s:
        before = s.get(Account, acc.id).updated_at
    client.put("/api/v1/me/language", headers=h, json={"preferred_language": "AR"})
    with new_session() as s:
        assert s.get(Account, acc.id).updated_at == before


# ---- database shape --------------------------------------------------------------------------------------------

def test_sd_6_3_admin_shape_enforced():
    """Administrator rows have no category and are always APPROVED (account_admin_shape)."""
    admin = make_account(role=Role.ADMIN)
    try:
        with unit_of_work() as uow:
            uow.session.get(Account, admin.id).status = "SUSPENDED"
        raise AssertionError("admin status change accepted")
    except IntegrityError:
        pass
