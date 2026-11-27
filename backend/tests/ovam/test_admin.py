"""Administrator review and account actions (FR-OVAM-02, 06; BR-OVAM-02, 07, 11, 13, 14; PFR-OVAM-01.4)."""

from __future__ import annotations

import threading

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.audit import AdminActionLog
from app.core.auth.models import Account, AccountStatus, AccountStatusLog, AuthSession, Role
from app.core.db import get_engine, new_session
from app.modules.ovam import stubs
from app.modules.ovam.models import ProfileChangeRequest
from tests.conftest import TEST_PASSWORD, login, make_account
from tests.ovam.conftest import act, business_form, code, fields, register

ACTIONS = ("approve", "reject", "suspend", "deactivate", "reactivate")


def _status(account_id) -> str:  # noqa: ANN001
    with new_session() as s:
        return s.get(Account, account_id).status


def _logs(account_id) -> list[AccountStatusLog]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(AccountStatusLog).where(AccountStatusLog.account_id == account_id)
                              .order_by(AccountStatusLog.created_at)).scalars())


def test_ac_ovam_07_pending_oldest_first_and_full_detail(client, admin, fixed_clock):
    ids = []
    for n in range(2):
        ids.append(register(client, business_form(name=f"Shop {n}")).json()["account"]["id"])
        fixed_clock.advance(minutes=5)
    items = client.get("/api/v1/admin/accounts?status=PENDING", headers=admin).json()["items"]
    assert [i["id"] for i in items] == ids
    detail = client.get(f"/api/v1/admin/accounts/{ids[0]}", headers=admin).json()
    acc = detail["account"]
    assert detail["document_available"] is True
    assert (acc["name"], acc["registration_number"], acc["contact_person_name"], acc["phone"]) == (
        "Shop 0", "123456", "Sara Khaled", "+962791234567")
    doc = client.get(f"/api/v1/admin/accounts/{ids[0]}/document", headers=admin)
    assert doc.status_code == 200 and doc.content.startswith(b"%PDF-")


def test_ac_ovam_08_approve_logs_admin_and_notifies(client, admin, sent):
    acc = make_account(status=AccountStatus.PENDING)
    r = act(client, admin, acc, "approve")
    assert r.status_code == 200 and r.json()["account"]["status"] == "APPROVED"
    log = _logs(acc.id)[-1]
    assert (log.event, log.from_status, log.to_status, log.actor_type) == ("APPROVED", "PENDING", "APPROVED", "ADMIN")
    assert log.actor_id is not None and log.created_at is not None
    assert sent.events(acc.id) == (["ACCOUNT_APPROVED"], ["ACCOUNT_APPROVED"])  # email + in-app/push


def test_ac_ovam_09_reject_needs_reason_and_org_sees_it(client, admin, sent):
    acc = make_account(status=AccountStatus.PENDING)
    for body in (None, "", "   "):
        r = act(client, admin, acc, "reject", body)
        assert r.status_code == 400 and fields(r) == {("reason", "REASON_REQUIRED")}
    assert act(client, admin, acc, "reject", "x" * 501).status_code == 400
    assert act(client, admin, acc, "reject", "  Licence unreadable  ").status_code == 200
    me = client.get("/api/v1/me", headers=login(client, acc)).json()["account"]
    assert me["status"] == "REJECTED" and me["last_decision"]["reason"] == "Licence unreadable"
    assert sent.events(acc.id) == (["ACCOUNT_REJECTED"], ["ACCOUNT_REJECTED"])


def test_ac_ovam_11_second_decision_refused(client, admin):
    acc = make_account(status=AccountStatus.PENDING)
    assert act(client, admin, acc, "approve").status_code == 200
    r = act(client, admin, acc, "reject", "too late")
    assert r.status_code == 409 and code(r) == "INVALID_STATUS" and r.json()["error"]["current_status"] == "APPROVED"
    assert _status(acc.id) == "APPROVED"


def test_br_ovam_14_two_admins_decide_at_the_same_moment(app, client):
    admins = [login(client, make_account(role=Role.ADMIN)) for _ in range(2)]
    acc = make_account(status=AccountStatus.PENDING)
    barrier, results = threading.Barrier(2), []

    def go(h, action, reason) -> None:  # noqa: ANN001
        c = TestClient(app, raise_server_exceptions=False)
        barrier.wait()
        results.append(act(c, h, acc, action, reason).status_code)

    threads = [threading.Thread(target=go, args=(admins[0], "approve", None)),
               threading.Thread(target=go, args=(admins[1], "reject", "no"))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == [200, 409]
    assert len([log for log in _logs(acc.id) if log.actor_type == "ADMIN"]) == 1


def test_ac_ovam_24_suspend_needs_reason(client, admin):
    acc = make_account()
    assert fields(act(client, admin, acc, "suspend")) == {("reason", "REASON_REQUIRED")}
    assert _status(acc.id) == "APPROVED"
    assert act(client, admin, acc, "suspend", "Complaint #14").status_code == 200
    log = _logs(acc.id)[-1]
    assert (log.to_status, log.reason) == ("SUSPENDED", "Complaint #14")


def test_ac_ovam_25_suspension_cancels_proposals_and_hides_the_account(client, admin, sent):
    acc = make_account()
    viewer = login(client, make_account())
    act(client, admin, acc, "suspend", "Complaint")
    assert sent.p1_calls == [acc.id]  # P1 ran in the suspension (proposals → CANCELLED, 2.5)
    assert ("COUNTERPARTY_UNAVAILABLE" in [e for _, e, _ in sent.notices])  # counterparties told after commit
    assert client.get(f"/api/v1/organizations/{acc.id}", headers=viewer).status_code == 404


def test_ac_ovam_26_reactivate_suspended_only(client, admin, sent):
    acc, gone = make_account(status=AccountStatus.SUSPENDED), make_account(status=AccountStatus.DEACTIVATED)
    r = act(client, admin, acc, "reactivate")
    assert r.status_code == 200 and r.json()["account"]["status"] == "APPROVED"
    assert sent.tr8_calls == [acc.id]  # TR8: matching may run again (2.5)
    r = act(client, admin, gone, "reactivate")
    assert r.status_code == 409 and r.json()["error"]["current_status"] == "DEACTIVATED"


def test_ac_ovam_27_suspension_email_only_reactivation_all_channels(client, admin, sent):
    acc = make_account()
    act(client, admin, acc, "suspend", "Complaint")
    assert sent.events(acc.id) == (["ACCOUNT_SUSPENDED"], [])
    assert sent.emails[-1][2]["reason"] == "Complaint"
    act(client, admin, acc, "reactivate")
    assert sent.events(acc.id) == (["ACCOUNT_SUSPENDED", "ACCOUNT_REACTIVATED"], ["ACCOUNT_REACTIVATED"])


def test_ac_ovam_28_deactivated_email_never_registers_again(client, admin, sent):
    acc = make_account(status=AccountStatus.SUSPENDED)
    assert fields(act(client, admin, acc, "deactivate")) == {("reason", "REASON_REQUIRED")}
    assert act(client, admin, acc, "deactivate", "Closed").status_code == 200
    assert _status(acc.id) == "DEACTIVATED" and sent.events(acc.id) == (["ACCOUNT_DEACTIVATED"], [])
    r = register(client, business_form(email=acc.email.upper()))
    assert r.status_code == 409 and code(r) == "EMAIL_TAKEN"


def test_ac_ovam_30_suspend_pending_refused_with_current_status(client, admin):
    acc = make_account(status=AccountStatus.PENDING)
    r = act(client, admin, acc, "suspend", "x")
    assert r.status_code == 409 and code(r) == "INVALID_STATUS" and r.json()["error"]["current_status"] == "PENDING"


def test_br_ovam_02_only_the_listed_transitions(client, admin):
    allowed = {
        ("PENDING", "approve"), ("PENDING", "reject"), ("APPROVED", "suspend"), ("APPROVED", "deactivate"),
        ("SUSPENDED", "deactivate"), ("SUSPENDED", "reactivate"),
    }
    for status in AccountStatus:
        for action in ACTIONS:
            acc = make_account(status=status)
            r = act(client, admin, acc, action, "reason")
            if (status.value, action) in allowed:
                assert r.status_code == 200, (status, action, r.text)
            else:
                assert r.status_code == 409 and r.json()["error"]["current_status"] == status.value, (status, action)
                assert _status(acc.id) == status.value


def test_ac_ovam_31_every_change_logged_and_append_only(client, admin):
    acc = make_account(status=AccountStatus.PENDING)
    act(client, admin, acc, "approve")
    act(client, admin, acc, "suspend", "Complaint")
    act(client, admin, acc, "reactivate")
    act(client, admin, acc, "deactivate", "Closed")
    logs = _logs(acc.id)
    assert [(log.from_status, log.to_status) for log in logs] == [
        ("PENDING", "APPROVED"), ("APPROVED", "SUSPENDED"), ("SUSPENDED", "APPROVED"), ("APPROVED", "DEACTIVATED")]
    assert all(log.actor_type == "ADMIN" and log.actor_id and log.created_at for log in logs)
    assert [log.reason for log in logs] == [None, "Complaint", None, "Closed"]
    with new_session() as s:
        assert len(s.execute(select(AdminActionLog).where(AdminActionLog.target_id == acc.id)).scalars().all()) == 4
    for sql in ("UPDATE account_status_log SET reason = 'x'", "DELETE FROM account_status_log"):
        with pytest.raises(DBAPIError), get_engine().begin() as conn:
            conn.execute(text(sql))


def test_ac_ovam_37_suspension_is_one_transaction(client, admin, sent):
    acc = make_account()
    h = login(client, acc)
    client.post("/api/v1/me/change-requests", headers=h, data={"requested_name": "New"}, files={"x": ("", b"", "text/plain")})
    assert act(client, admin, acc, "suspend", "Complaint").status_code == 200
    with new_session() as s:
        cr = s.execute(select(ProfileChangeRequest).where(ProfileChangeRequest.account_id == acc.id)).scalar_one()
        sessions = s.execute(select(AuthSession).where(AuthSession.account_id == acc.id)).scalars().all()
    assert (cr.status, cr.decided_by_type, cr.decided_by_id) == ("CANCELLED", "SYSTEM", None)
    assert sent.p1_calls == [acc.id] and all(x.end_reason == "ACCOUNT_SUSPENDED" for x in sessions)


def test_ac_ovam_37_failed_proposal_cancel_rolls_everything_back(client, admin, sent, monkeypatch):
    acc = make_account()
    h = login(client, acc)
    client.post("/api/v1/me/change-requests", headers=h, data={"requested_name": "New"}, files={"x": ("", b"", "text/plain")})

    def broken(session, account_id):  # noqa: ANN001, ANN202
        raise RuntimeError("P1 failed")

    monkeypatch.setattr(stubs, "cancel_pending_proposals", broken)
    r = act(client, admin, acc, "suspend", "Complaint")
    assert r.status_code == 500 and code(r) == "SERVER_ERROR"
    assert _status(acc.id) == "APPROVED" and len(_logs(acc.id)) == 0
    with new_session() as s:
        cr = s.execute(select(ProfileChangeRequest).where(ProfileChangeRequest.account_id == acc.id)).scalar_one()
    assert cr.status == "PENDING"
    assert client.get("/api/v1/me", headers=h).status_code == 200  # session still open
    assert sent.emails == [] and sent.notices == []  # nothing sent for a change that did not happen


def test_ac_ovam_38_suspended_app_gets_suspended_then_login(client, admin):
    acc = make_account()
    h = login(client, acc)
    act(client, admin, acc, "suspend", "Complaint")
    r = client.get("/api/v1/me", headers=h)
    assert r.status_code == 403 and code(r) == "ACCOUNT_SUSPENDED"
    r = client.post("/api/v1/auth/login", json={"email": acc.email, "password": TEST_PASSWORD})
    assert code(r) == "ACCOUNT_SUSPENDED"
    act(client, admin, acc, "reactivate")
    assert code(client.get("/api/v1/me", headers=h)) == "UNAUTHENTICATED"  # the ended session stays ended


def test_ac_ovam_39_admin_accounts_are_never_targets(client, admin):
    target = make_account(role=Role.ADMIN)
    for action in ACTIONS:
        r = act(client, admin, target, action, "reason")
        assert r.status_code == 404 and code(r) == "NOT_FOUND", action
    assert client.get(f"/api/v1/admin/accounts/{target.id}", headers=admin).status_code == 404
    listed = [i["id"] for i in client.get("/api/v1/admin/accounts", headers=admin).json()["items"]]
    assert str(target.id) not in listed
    assert _status(target.id) == "APPROVED"


def test_br_ovam_13_admin_has_identity_fields_only(client, admin):
    me = client.get("/api/v1/me", headers=admin).json()["account"]
    assert me["role"] == "ADMIN" and me["status"] == "APPROVED"
    assert all(me[k] is None for k in ("category", "org_type", "phone", "registration_number", "address_text", "logo_url"))
    assert code(client.post("/api/v1/me/resubmit", headers=admin)) == "FORBIDDEN"


def test_br_ovam_07_every_account_event_emails(client, admin, sent):
    acc = make_account(status=AccountStatus.PENDING)
    act(client, admin, acc, "approve")
    act(client, admin, acc, "suspend", "a")
    act(client, admin, acc, "reactivate")
    act(client, admin, acc, "deactivate", "b")
    emails, notices = sent.events(acc.id)
    assert emails == ["ACCOUNT_APPROVED", "ACCOUNT_SUSPENDED", "ACCOUNT_REACTIVATED", "ACCOUNT_DEACTIVATED"]
    assert notices == ["ACCOUNT_APPROVED", "ACCOUNT_REACTIVATED"]
    # Delivered in the recipient's language (FR-BIA-04): the 2.8 email sender renders at send time.
    from app.modules.na.providers import set_providers
    from app.modules.na.senders import run_email_once

    class Inbox:
        subjects: list[str] = []

        def send(self, to, email):  # noqa: ANN001, ANN202
            self.subjects.append(email.subject)

    inbox = Inbox()
    set_providers(email=inbox)
    try:
        run_email_once()
    finally:
        set_providers()
    assert len(inbox.subjects) == 4 and all("نعمة" in s for s in inbox.subjects)  # make_account's language is AR


def test_br_ovam_11_accounts_kept_and_every_actor_recorded(app, client, admin):
    r = register(client, business_form())
    account_id = r.json()["account"]["id"]
    act(client, admin, account_id, "approve")
    h = {"Authorization": f"Bearer {r.json()['session']['token']}"}
    client.post("/api/v1/me/change-requests", headers=h, data={"requested_name": "New"}, files={"x": ("", b"", "text/plain")})
    act(client, admin, account_id, "deactivate", "Closed")
    assert [log.actor_type for log in _logs(account_id)] == ["ORGANIZATION", "ADMIN", "ADMIN"]
    with new_session() as s:
        cr = s.execute(select(ProfileChangeRequest).where(ProfileChangeRequest.account_id == account_id)).scalar_one()
        assert s.get(Account, account_id) is not None  # never deleted
    assert cr.decided_by_type == "SYSTEM"
    deletes = [r.path for r in app.routes if "DELETE" in getattr(r, "methods", set()) and "account" in r.path]
    assert deletes == []
