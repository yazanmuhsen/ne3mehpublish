"""2.1 account events delivered by 2.8 (BR-OVAM-07, DR §2.8 Account row, FR-NA-02, FR-NA-04.1)."""

from __future__ import annotations

from sqlalchemy import select

from app.core.auth.models import AccountStatus, Role
from app.core.db import new_session
from app.core.jobs.pollers import run_pollers
from app.modules.na.models import DeviceToken, EmailOutbox, Notification
from tests.conftest import login, make_account
from tests.na.conftest import add_device
from tests.ovam.conftest import act, bearer, business_form, register


def _notes(account_id) -> list[Notification]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.recipient_id == account_id)
                              .order_by(Notification.created_at)).scalars())


def _emails(account_id) -> list[EmailOutbox]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(EmailOutbox).where(EmailOutbox.account_id == account_id)
                              .order_by(EmailOutbox.created_at)).scalars())


def test_demo_admin_approves_org_gets_push_and_center_entry_mark_all_read_clears(client, push, email):
    admin = login(client, make_account(role=Role.ADMIN))
    r = register(client, business_form(preferred_language="EN"))
    h, account_id = bearer(r), r.json()["account"]["id"]
    client.post("/api/v1/me/device-tokens", headers=h, json={"token": "org-phone-token-1", "platform": "ANDROID"})
    assert act(client, admin, account_id, "approve").status_code == 200
    run_pollers()  # the worker's next poll
    [(message, tokens)] = push.sent
    assert tokens == ["org-phone-token-1"] and message.title == "Your account was approved"
    assert message.data["event_code"] == "ACCOUNT_APPROVED" and message.data["target_type"] == "ACCOUNT"
    assert email.sent[0][1].subject == "Your Ne3meh account is approved"
    center = client.get("/api/v1/notifications", headers=h).json()
    assert center["unread_count"] == 1 and center["items"][0]["event_code"] == "ACCOUNT_APPROVED"
    client.post("/api/v1/notifications/read-all", headers=h)
    assert client.get("/api/v1/notifications", headers=h).json()["unread_count"] == 0


def test_br_ovam_07_reject_twice_after_resubmit_notifies_twice(client):
    admin = login(client, make_account(role=Role.ADMIN))
    r = register(client, business_form())
    h, account_id = bearer(r), r.json()["account"]["id"]
    act(client, admin, account_id, "reject", "Licence unreadable")
    client.post("/api/v1/me/resubmit", headers=h)
    act(client, admin, account_id, "reject", "Still unreadable")
    notes = _notes(account_id)
    assert [(n.event_code, n.params) for n in notes] == [
        ("ACCOUNT_REJECTED", {"reason": "Licence unreadable"}), ("ACCOUNT_REJECTED", {"reason": "Still unreadable"})]
    assert [e.event_code for e in _emails(account_id)] == ["ACCOUNT_REJECTED", "ACCOUNT_REJECTED"]


def test_fr_na_02_suspension_email_only_and_devices_removed(client):
    admin = login(client, make_account(role=Role.ADMIN))
    acc = make_account()
    add_device(acc.id)
    act(client, admin, acc, "suspend", "Complaint #14")
    assert _notes(acc.id) == []
    [e] = _emails(acc.id)
    assert (e.event_code, e.params) == ("ACCOUNT_SUSPENDED", {"reason": "Complaint #14"})
    with new_session() as s:
        assert s.execute(select(DeviceToken).where(DeviceToken.account_id == acc.id)).first() is None
    act(client, admin, acc, "reactivate")
    assert [n.event_code for n in _notes(acc.id)] == ["ACCOUNT_REACTIVATED"]  # email + in-app + push again


def test_fr_na_04_1_change_request_approved_carries_previous_and_new(client):
    from app.core.auth.models import Category

    admin = login(client, make_account(role=Role.ADMIN))
    acc = make_account(category=Category.CHARITY, name="Hope Society")
    h = login(client, acc)
    from tests.ovam.conftest import PDF

    cr = client.post("/api/v1/me/change-requests", headers=h, data={"requested_registration_number": "CH-2"},
                     files={"document": ("d.pdf", PDF, "application/pdf")}).json()["change_request"]
    client.post(f"/api/v1/admin/change-requests/{cr['id']}/approve", headers=admin)
    [n] = _notes(acc.id)
    assert n.event_code == "CHANGE_REQUEST_APPROVED"
    assert n.params == {"previous": {"registration_number": "REG-1"}, "new": {"registration_number": "CH-2"}}
    assert (n.target_type, str(n.target_id)) == ("PROFILE_CHANGE_REQUEST", cr["id"])
    assert _emails(acc.id) == []  # in-app + push only


def test_gr_15_password_reset_is_email_only(client):
    acc = make_account(status=AccountStatus.PENDING)
    client.post("/api/v1/auth/password-reset/request", json={"email": acc.email})
    [e] = _emails(acc.id)
    assert e.event_code == "PASSWORD_RESET" and e.params["link"].startswith("ne3meh://reset?token=")
    assert _notes(acc.id) == []
