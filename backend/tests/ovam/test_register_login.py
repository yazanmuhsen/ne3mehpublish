"""Registration, login, lockout, password reset, sessions (FR-OVAM-01, 04; BR-OVAM-01, 04, 05, 08, 10, 14; SD ED-13)."""

from __future__ import annotations

import threading

from fastapi.testclient import TestClient
from sqlalchemy import func, select

from app.core.auth.models import Account, AccountStatus, AccountStatusLog, Category, Role
from app.core.config import get_config
from app.core.db import new_session
from tests.conftest import TEST_PASSWORD, login, make_account
from tests.ovam.conftest import PASSWORD, bearer, business_form, code, fields, register


def _accounts(email: str | None = None) -> int:
    with new_session() as s:
        stmt = select(func.count()).select_from(Account)
        if email:
            stmt = stmt.where(Account.email == email.lower())
        return s.execute(stmt).scalar_one()


def _login(client: TestClient, email: str, password: str):  # noqa: ANN202
    return client.post("/api/v1/auth/login", json={"email": email, "password": password})


# ---- registration -----------------------------------------------------------------------------------------


def test_ac_ovam_01_email_taken_any_status_any_case(client):
    for status in AccountStatus:
        existing = make_account(status=status, email=f"taken-{status.value.lower()}@test.example")
        r = register(client, business_form(email=existing.email.upper()))
        assert r.status_code == 409 and code(r) == "EMAIL_TAKEN", status
    assert _accounts() == len(AccountStatus)


def test_ac_ovam_02_business_registration_pending_donator_logged_in(client):
    form = business_form()
    r = register(client, form)
    assert r.status_code == 201, r.text
    acc = r.json()["account"]
    assert acc["status"] == "PENDING" and acc["org_type"] == "DONATOR" and acc["category"] == "BUSINESS"
    assert acc["kind"] is None and acc["has_document"] is True and acc["email"] == form["email"].lower()
    assert r.json()["session"]["idle_timeout_seconds"] == 1800
    me = client.get("/api/v1/me", headers=bearer(r))
    assert me.status_code == 200 and me.json()["account"]["status"] == "PENDING"  # the "under review" status screen


def test_ac_ovam_03_charity_school_university_need_number_and_document(client):
    for category in ("CHARITY", "SCHOOL", "UNIVERSITY"):
        r = register(client, business_form(category=category, registration_number=""), document=None)
        assert r.status_code == 400 and code(r) == "VALIDATION_ERROR"
        assert fields(r) >= {("registration_number", "FIELD_REQUIRED"), ("document", "DOCUMENT_REQUIRED")}, category
    assert _accounts() == 0


def test_ac_ovam_04_independent_volunteer_without_number_or_document(client):
    form = business_form(category="INDEPENDENT_VOLUNTEER", registration_number=None, latitude=None, longitude=None,
                         participant_count="3")
    r = register(client, form, document=None)
    assert r.status_code == 201, r.text
    acc = r.json()["account"]
    assert (acc["org_type"], acc["kind"], acc["status"], acc["participant_count"]) == ("VOLUNTEER_PROVIDER", "INDEPENDENT", "PENDING", 3)
    assert acc["registration_number"] is None and acc["has_document"] is False
    for bad in ("0", "abc"):
        r = register(client, form | {"email": f"v{bad}@test.example", "participant_count": bad}, document=None)
        assert r.status_code == 400 and fields(r) == {("participant_count", "PARTICIPANTS_INVALID")}, bad


def test_ac_ovam_05_each_invalid_field_has_its_own_code(client):
    r = register(client, business_form(email="not-an-email", phone="12", password="abcdefgh"))
    assert r.status_code == 400
    assert fields(r) >= {("email", "EMAIL_INVALID"), ("phone", "PHONE_INVALID"), ("password", "PASSWORD_WEAK")}
    r = register(client, business_form(phone="+9627912345678901"))  # 16 digits
    assert fields(r) == {("phone", "PHONE_INVALID")}


def test_ac_ovam_06_client_role_and_status_ignored(client):
    r = register(client, business_form(role="ADMIN", status="APPROVED", org_type="RECEIVER"))
    assert r.status_code == 201
    acc = r.json()["account"]
    assert (acc["role"], acc["status"], acc["org_type"]) == ("ORG", "PENDING", "DONATOR")


def test_ac_ovam_42_repeated_register_creates_one_account(client):
    form = business_form()
    assert register(client, form).status_code == 201
    again = register(client, form)
    assert again.status_code == 409 and code(again) == "EMAIL_TAKEN"
    assert _accounts(form["email"]) == 1


def test_br_ovam_14_simultaneous_registrations_one_account(app):
    form = business_form()
    barrier, results = threading.Barrier(2), []

    def go() -> None:
        c = TestClient(app, raise_server_exceptions=False)
        barrier.wait()
        results.append(register(c, form).status_code)

    threads = [threading.Thread(target=go) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == [201, 409] and _accounts(form["email"]) == 1


def test_br_ovam_01_category_decides_type_and_kind(client):
    expected = {
        "BUSINESS": ("DONATOR", None), "CHARITY": ("RECEIVER", None), "SCHOOL": ("VOLUNTEER_PROVIDER", "INSTITUTIONAL"),
        "UNIVERSITY": ("VOLUNTEER_PROVIDER", "INSTITUTIONAL"),
    }
    for category, (org_type, kind) in expected.items():
        r = register(client, business_form(category=category, latitude=None if category in ("SCHOOL", "UNIVERSITY") else "31.9",
                                           longitude=None if category in ("SCHOOL", "UNIVERSITY") else "35.9"))
        assert r.status_code == 201, (category, r.text)
        assert (r.json()["account"]["org_type"], r.json()["account"]["kind"]) == (org_type, kind)
    r = register(client, business_form(category="CHARITY", latitude=None, longitude=None))
    assert fields(r) == {("latitude", "LOCATION_REQUIRED")}  # Donator and Receiver need a map location
    assert fields(register(client, business_form(category="HOSPITAL"))) == {("category", "CATEGORY_INVALID")}


def test_br_ovam_04_lengths_trimmed_and_eastern_digits(client):
    r = register(client, business_form(name=" A ", contact_person_name="x" * 101, phone="٠٧٩١٢٣٤٥٦٧٨"))
    assert fields(r) == {("name", "LENGTH_INVALID"), ("contact_person_name", "LENGTH_INVALID")}
    r = register(client, business_form(name="  Fresh Mart  ", phone="٠٧٩١٢٣٤٥٦٧٨", email="  New@Shop.Example "))
    acc = r.json()["account"]
    assert (acc["name"], acc["phone"], acc["email"]) == ("Fresh Mart", "07912345678", "new@shop.example")


def test_br_ovam_09_registration_document_type_from_content(client):
    assert register(client, business_form(), document=b"\xff\xd8\xff\xe0" + b"\0" * 40, filename="l.jpg").status_code == 201
    r = register(client, business_form(), document=b"just text", filename="licence.pdf")
    assert r.status_code == 415 and code(r) == "FILE_TYPE_NOT_ALLOWED"


def test_br_ovam_05_registration_logs_registered_by_the_organization(client):
    r = register(client, business_form())
    with new_session() as s:
        [log] = s.execute(select(AccountStatusLog)).scalars().all()
    assert (log.event, log.from_status, log.to_status, log.actor_type) == ("REGISTERED", None, "PENDING", "ORGANIZATION")
    assert str(log.actor_id) == r.json()["account"]["id"]


# ---- login ------------------------------------------------------------------------------------------------


def test_ac_ovam_14_approved_pending_and_admin_each_reach_their_start(client):
    for acc, expected in (
        (make_account(), ("ORG", "APPROVED")),
        (make_account(status=AccountStatus.PENDING), ("ORG", "PENDING")),
        (make_account(role=Role.ADMIN), ("ADMIN", "APPROVED")),
    ):
        r = _login(client, acc.email, TEST_PASSWORD)
        assert r.status_code == 200
        assert (r.json()["account"]["role"], r.json()["account"]["status"]) == expected


def test_ac_ovam_15_unknown_email_and_wrong_password_same_answer(client):
    acc = make_account()
    a, b = _login(client, acc.email, "Wrong-pass-1"), _login(client, "nobody@test.example", "Wrong-pass-1")
    assert a.status_code == b.status_code == 401 and a.json() == b.json() and code(a) == "INVALID_CREDENTIALS"


def test_ac_ovam_16_five_failures_lock_for_15_minutes(client, fixed_clock):
    for role in (Role.ORG, Role.ADMIN):  # also administrators
        acc = make_account(role=role)
        codes = [code(_login(client, acc.email, "Wrong-pass-1")) for _ in range(5)]
        assert codes == ["INVALID_CREDENTIALS"] * 4 + ["ACCOUNT_LOCKED"]
        fixed_clock.advance(minutes=14, seconds=59)
        r = _login(client, acc.email, TEST_PASSWORD)
        assert r.status_code == 423 and code(r) == "ACCOUNT_LOCKED" and r.json()["error"]["locked_until"]
        fixed_clock.advance(seconds=1)
        assert _login(client, acc.email, TEST_PASSWORD).status_code == 200


def test_ac_ovam_16_success_resets_the_count(client):
    acc = make_account()
    for _ in range(4):
        _login(client, acc.email, "Wrong-pass-1")
    assert _login(client, acc.email, TEST_PASSWORD).status_code == 200
    codes = [code(_login(client, acc.email, "Wrong-pass-1")) for _ in range(4)]
    assert codes == ["INVALID_CREDENTIALS"] * 4
    assert _login(client, acc.email, TEST_PASSWORD).status_code == 200


def test_ac_ovam_20_suspended_and_deactivated_refused_with_status(client):
    for status, expected in ((AccountStatus.SUSPENDED, "ACCOUNT_SUSPENDED"), (AccountStatus.DEACTIVATED, "ACCOUNT_DEACTIVATED")):
        r = _login(client, make_account(status=status).email, TEST_PASSWORD)
        assert r.status_code == 403 and code(r) == expected


def test_ac_ovam_18_idle_30_minutes_session_expired(client, fixed_clock):
    h = login(client, make_account())
    fixed_clock.advance(minutes=30, seconds=1)
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 401 and code(r) == "SESSION_EXPIRED"


def test_ac_ovam_19_logout_ends_the_session(client):
    h = login(client, make_account())
    assert client.post("/api/v1/auth/logout", headers=h).status_code == 204
    assert code(client.get("/api/v1/me", headers=h)) == "UNAUTHENTICATED"


def test_sd_ed_13_rate_limit_per_ip_and_email(client, monkeypatch, fixed_clock):
    """10 per minute window; the clock is fixed so all calls fall in one window (never the wall clock)."""
    monkeypatch.setattr(get_config(), "rate_limit_per_minute", 10)
    acc = make_account()
    codes = [_login(client, acc.email, "Wrong-pass-1").status_code for _ in range(11)]
    assert 429 not in codes[:10] and codes[10] == 429
    assert code(_login(client, acc.email, TEST_PASSWORD)) == "RATE_LIMITED"
    fixed_clock.advance(minutes=1)  # a new window: the limit no longer applies (the 15-minute lock still does)
    assert code(_login(client, acc.email, TEST_PASSWORD)) == "ACCOUNT_LOCKED"


# ---- password reset ---------------------------------------------------------------------------------------


def test_ac_ovam_17_reset_same_answer_link_clears_lock_single_use(client, sent):
    acc = make_account()
    for _ in range(5):
        _login(client, acc.email, "Wrong-pass-1")  # locked
    unknown = client.post("/api/v1/auth/password-reset/request", json={"email": "nobody@test.example"})
    known = client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    assert unknown.status_code == known.status_code == 202 and unknown.json() == known.json()
    assert [e for _, e, _ in sent.emails] == ["PASSWORD_RESET"]  # only the registered email gets a link
    token = sent.reset_link_token()
    r = client.post("/api/v1/auth/password-reset/confirm", json={"token": token, "new_password": "weakweak"})
    assert r.status_code == 400 and fields(r) == {("new_password", "PASSWORD_WEAK")}
    assert client.post("/api/v1/auth/password-reset/confirm", json={"token": token, "new_password": "NewPass123"}).status_code == 204
    assert _login(client, acc.email, "NewPass123").status_code == 200  # the lock is cleared
    r = client.post("/api/v1/auth/password-reset/confirm", json={"token": token, "new_password": "NewPass456"})
    assert r.status_code == 400 and code(r) == "INVALID_OR_EXPIRED_TOKEN"


def test_ac_ovam_17_reset_link_expires_after_one_hour(client, sent, fixed_clock):
    acc = make_account()
    client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    token = sent.reset_link_token()
    fixed_clock.advance(minutes=60)
    r = client.post("/api/v1/auth/password-reset/confirm", json={"token": token, "new_password": "NewPass123"})
    assert code(r) == "INVALID_OR_EXPIRED_TOKEN"


def test_ac_ovam_17_second_request_invalidates_the_first(client, sent):
    acc = make_account()
    client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    first = sent.reset_link_token()
    client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    second = sent.reset_link_token()
    assert code(client.post("/api/v1/auth/password-reset/confirm", json={"token": first, "new_password": "NewPass123"})) == "INVALID_OR_EXPIRED_TOKEN"
    assert client.post("/api/v1/auth/password-reset/confirm", json={"token": second, "new_password": "NewPass123"}).status_code == 204


def test_br_ovam_05_reset_keeps_other_sessions_and_works_for_any_status(client, sent):
    acc = make_account(status=AccountStatus.SUSPENDED)
    client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    assert client.post("/api/v1/auth/password-reset/confirm",
                       json={"token": sent.reset_link_token(), "new_password": PASSWORD}).status_code == 204
    assert code(_login(client, acc.email, PASSWORD)) == "ACCOUNT_SUSPENDED"  # the new password works; status still applies
    approved = make_account()
    h = login(client, approved)
    client.post("/api/v1/auth/password-reset/request", json={"email": approved.email})
    client.post("/api/v1/auth/password-reset/confirm", json={"token": sent.reset_link_token(), "new_password": PASSWORD})
    assert client.get("/api/v1/me", headers=h).status_code == 200  # A-OVAM-17


def test_br_ovam_08_participant_count_stored_without_names(client):
    r = register(client, business_form(category="INDEPENDENT_VOLUNTEER", registration_number=None, latitude=None,
                                       longitude=None, participant_count="٣"), document=None)
    assert r.status_code == 201 and r.json()["account"]["participant_count"] == 3
    with new_session() as s:
        acc = s.get(Account, r.json()["account"]["id"])
    assert acc.category == Category.INDEPENDENT_VOLUNTEER.value and acc.document_file_id is None

