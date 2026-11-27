"""Push and email delivery (PFR-NA-01, FR-NA-02, FR-BIA-04, NFR-PERF-05, GR-07, SD §12.3)."""

from __future__ import annotations

import threading
import uuid
from datetime import timedelta

import pytest
from sqlalchemy import select

from app.core.auth.models import Account, AccountStatus
from app.core.db import new_session, unit_of_work
from app.core.jobs.pollers import registered_pollers, run_pollers
from app.modules.na import EventCode, notify, send_account_email
from app.modules.na.jobs import purge_finished_emails
from app.modules.na.models import DeviceToken, EmailOutbox, Notification
from app.modules.na.providers import (
    FcmPushProvider,
    PushMessage,
    SmtpEmailProvider,
    TokenResult,
    classify_fcm_response,
)
from app.modules.na.senders import backoff, claim_push_batch, run_email_once, run_push_once
from app.modules.na.templates import email_text, push_text
from tests.conftest import make_account, set_status
from tests.na.conftest import add_device


def _note(account_id, event=EventCode.CHANGE_REQUEST_APPROVED, params=None, target=None) -> uuid.UUID:  # noqa: ANN001
    params = {"previous": {"name": "Old"}, "new": {"name": "New"}} if params is None else params
    with unit_of_work() as uow:
        notify(uow.session, [account_id], event, params, target or ("PROFILE_CHANGE_REQUEST", uuid.uuid4()))
    with new_session() as s:
        return s.execute(select(Notification.id).where(Notification.recipient_id == account_id)
                         .order_by(Notification.created_at.desc())).scalars().first()


def _n(nid: uuid.UUID) -> Notification:
    with new_session() as s:
        return s.get(Notification, nid)


def _mail(account_id, event=EventCode.ACCOUNT_APPROVED, params=None) -> EmailOutbox:  # noqa: ANN001
    with unit_of_work() as uow:
        send_account_email(uow.session, account_id, event, params or {})
    with new_session() as s:
        return s.execute(select(EmailOutbox).where(EmailOutbox.account_id == account_id)).scalars().first()


def _e(eid: uuid.UUID) -> EmailOutbox:
    with new_session() as s:
        return s.get(EmailOutbox, eid)


# ---- push ------------------------------------------------------------------------------------------------------


def test_nfr_perf_05_delivered_on_the_first_poll_after_commit(push, fixed_clock):
    acc = make_account(language="EN")
    token = add_device(acc.id)
    nid = _note(acc.id)
    assert {"na_push", "na_email"} <= set(registered_pollers())
    run_pollers()  # the worker calls this every 2 s (worker_poll_seconds)
    n = _n(nid)
    assert (n.push_status, n.push_attempts, n.push_sent_at) == ("SENT", 1, fixed_clock.now())
    [(message, tokens)] = push.sent
    assert tokens == [token]
    assert message.data == {"notification_id": str(nid), "event_code": "CHANGE_REQUEST_APPROVED",
                            "target_type": "PROFILE_CHANGE_REQUEST", "target_id": str(n.target_id)}


def test_pfr_na_01_every_device_of_the_account(push):
    acc = make_account()
    tokens = {add_device(acc.id), add_device(acc.id, platform="IOS")}
    _note(acc.id)
    run_push_once()
    assert set(push.sent[0][1]) == tokens


def test_fr_bia_04_language_of_the_recipient_at_send_time(push):
    acc = make_account(language="EN")
    add_device(acc.id)
    _note(acc.id)
    with unit_of_work() as uow:  # the org switches to Arabic before the worker sends
        uow.session.get(Account, acc.id).preferred_language = "AR"
    run_push_once()
    message = push.sent[0][0]
    assert message.title == "تمت الموافقة على تعديل ملفك"
    assert message.body == "تغيّر الاسم من Old إلى New"  # the names as entered (GR-14)


def test_fr_na_02_suspended_after_the_notice_was_written_is_skipped(push):
    acc = make_account()
    add_device(acc.id)
    nid = _note(acc.id)
    set_status(acc.id, AccountStatus.SUSPENDED)
    run_push_once()
    assert push.sent == [] and (_n(nid).push_status, _n(nid).push_last_error) == ("SKIPPED", "ACCOUNT_RESTRICTED")


def test_pfr_na_01_no_device_keeps_the_in_app_row(push):
    acc = make_account()
    nid = _note(acc.id)
    run_push_once()
    n = _n(nid)
    assert (n.push_status, n.push_last_error, n.read_at) == ("SKIPPED", "NO_DEVICE", None)


def test_pfr_na_01_invalid_tokens_removed(push):
    acc = make_account()
    good, gone = add_device(acc.id), add_device(acc.id)
    push.outcome[gone] = (TokenResult.INVALID, "404 UNREGISTERED")
    nid = _note(acc.id)
    run_push_once()
    assert _n(nid).push_status == "SENT"
    with new_session() as s:
        assert s.execute(select(DeviceToken.token)).scalars().all() == [good]


def test_pfr_na_01_all_tokens_invalid_ends_as_no_device(push):
    acc = make_account()
    only = add_device(acc.id)
    push.outcome[only] = (TokenResult.INVALID, "404 UNREGISTERED")
    nid = _note(acc.id)
    run_push_once()
    assert (_n(nid).push_status, _n(nid).push_last_error) == ("SKIPPED", "NO_DEVICE")


def test_sd_12_3_push_retries_1_2_4_8_16_minutes_then_failed(push, fixed_clock):
    acc = make_account()
    token = add_device(acc.id)
    push.outcome[token] = (TokenResult.RETRY, "503 UNAVAILABLE")
    nid = _note(acc.id)
    waits = []
    for _ in range(5):
        run_push_once()
        n = _n(nid)
        assert n.push_status == "PENDING"
        waits.append(n.push_next_at - fixed_clock.now())
        fixed_clock.advance(seconds=59)
        run_push_once()  # not due yet: nothing is sent
        assert _n(nid).push_attempts == n.push_attempts
        fixed_clock.set(n.push_next_at)
    assert waits == [timedelta(minutes=m) for m in (1, 2, 4, 8, 16)]
    run_push_once()  # 6th attempt
    n = _n(nid)
    assert (n.push_status, n.push_attempts, n.push_last_error) == ("FAILED", 6, "503 UNAVAILABLE")
    assert len(push.sent) == 6


def test_gr_07_provider_crash_retries_and_never_touches_the_change(push, fixed_clock):
    acc = make_account()
    add_device(acc.id)
    nid = _note(acc.id)
    push.crash = ConnectionError("FCM down")
    run_push_once()
    n = _n(nid)
    assert n.push_status == "PENDING" and n.push_attempts == 1 and "FCM down" in n.push_last_error
    push.crash = None
    fixed_clock.advance(minutes=1)
    run_push_once()
    assert _n(nid).push_status == "SENT"


def test_ed_07_two_workers_never_claim_the_same_notification(push):
    acc = make_account()
    for _ in range(10):
        _note(acc.id, params={"i": uuid.uuid4().hex})
    claimed, lock, barrier = [], threading.Lock(), threading.Barrier(2)

    def worker() -> None:
        barrier.wait()
        ids = claim_push_batch(limit=10)
        with lock:
            claimed.extend(ids)

    threads = [threading.Thread(target=worker) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert len(claimed) == len(set(claimed)) == 10


def test_ed_07_expired_lease_is_claimed_again(push, fixed_clock):
    acc = make_account()
    nid = _note(acc.id)
    assert claim_push_batch() == [nid]  # a worker claimed it and crashed
    assert claim_push_batch() == []
    fixed_clock.advance(seconds=301)  # job_lease_seconds
    assert claim_push_batch() == [nid]


def test_backoff_schedule():
    assert [backoff(n) for n in range(1, 7)] == [timedelta(minutes=m) for m in (1, 2, 4, 8, 16, 16)]


# ---- email ------------------------------------------------------------------------------------------------------


def test_gr_15_account_email_sent_in_the_recipients_language(push, email):
    acc = make_account(language="AR")
    row = _mail(acc.id, EventCode.ACCOUNT_REJECTED, {"reason": "The licence is unreadable"})
    run_email_once()
    [(to, text)] = email.sent
    with new_session() as s:
        assert to == s.get(Account, acc.id).email
    assert text.subject == "لم تتم الموافقة على تسجيلكم في نعمة"
    assert "السبب: The licence is unreadable" in text.text  # the reason as entered
    assert 'dir="rtl"' in text.html
    e = _e(row.id)
    assert (e.status, e.attempts) == ("SENT", 1) and e.sent_at and e.finished_at


def test_fr_na_02_suspension_email_reaches_the_suspended_account(push, email):
    acc = make_account(status=AccountStatus.SUSPENDED, language="EN")
    _mail(acc.id, EventCode.ACCOUNT_SUSPENDED, {"reason": "Complaint #14"})
    run_email_once()
    assert email.sent[0][1].subject == "Your Ne3meh account is suspended"
    assert "Reason: Complaint #14" in email.sent[0][1].text


def test_nfr_sec_07_reset_link_not_kept_after_sending(push, email):
    acc = make_account(language="EN")
    row = _mail(acc.id, EventCode.PASSWORD_RESET, {"link": "ne3meh://reset?token=abc", "expires_at": "2026-11-21T10:00:00+00:00"})
    run_email_once()
    text = email.sent[0][1]
    assert "ne3meh://reset?token=abc" in text.text and '<a href="ne3meh://reset?token=abc">' in text.html
    assert "2026-11-21 13:00" in text.text  # expiry in Amman time (UTC+3 all year)
    assert _e(row.id).params == {"expires_at": "2026-11-21T10:00:00+00:00"}


def test_sd_12_3_email_retries_then_failed_and_scrubbed(push, email, fixed_clock):
    acc = make_account()
    row = _mail(acc.id, EventCode.PASSWORD_RESET, {"link": "ne3meh://reset?token=zzz", "expires_at": "2026-11-21T10:00:00+00:00"})
    email.fail = ConnectionRefusedError("SMTP down")
    for minutes in (1, 2, 4, 8, 16):
        run_email_once()
        e = _e(row.id)
        assert e.status == "PENDING" and e.next_attempt_at - fixed_clock.now() == timedelta(minutes=minutes)
        fixed_clock.set(e.next_attempt_at)
    run_email_once()
    e = _e(row.id)
    assert (e.status, e.attempts) == ("FAILED", 6) and e.finished_at and "link" not in e.params


def test_finished_emails_purged_after_30_days(push, email, fixed_clock):
    acc = make_account()
    row = _mail(acc.id)
    run_email_once()
    fixed_clock.advance(days=29)
    assert purge_finished_emails() == 0
    fixed_clock.advance(days=2)
    assert purge_finished_emails() == 1 and _e(row.id) is None


# ---- providers and templates ------------------------------------------------------------------------------------


def test_pfr_na_01_fcm_error_classification():
    assert classify_fcm_response(200, "{}") == (TokenResult.OK, None)
    assert classify_fcm_response(404, '{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}')[0] == TokenResult.INVALID
    assert classify_fcm_response(400, '{"error":{"message":"The registration token is not a valid FCM registration token"}}')[0] == TokenResult.INVALID
    for status in (400, 401, 403, 429, 500, 503):
        assert classify_fcm_response(status, '{"error":{"status":"UNAVAILABLE"}}')[0] == TokenResult.RETRY


def test_pfr_na_01_fcm_request_shape():
    import httpx

    seen = []

    def handler(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        return httpx.Response(404 if b"gone-token" in request.content else 200, json={"error": {"details": [{"errorCode": "UNREGISTERED"}]}})

    provider = FcmPushProvider.__new__(FcmPushProvider)  # skip the key file; the token is faked below
    provider._project = "ne3meh-test"
    provider._client = httpx.Client(transport=httpx.MockTransport(handler))
    provider._access_token = lambda: "access-token"
    result = provider.send(PushMessage("Title", "Body", {"event_code": "NEW_MESSAGE"}), ["good-token", "gone-token"])
    assert result["good-token"][0] == TokenResult.OK and result["gone-token"][0] == TokenResult.INVALID
    import json

    body = json.loads(seen[0].content)["message"]
    assert str(seen[0].url) == "https://fcm.googleapis.com/v1/projects/ne3meh-test/messages:send"
    assert seen[0].headers["Authorization"] == "Bearer access-token"
    assert body["notification"] == {"title": "Title", "body": "Body"} and body["data"] == {"event_code": "NEW_MESSAGE"}
    assert body["android"] == {"priority": "HIGH", "notification": {"channel_id": "ne3meh_default"}}


def test_gr_15_smtp_message_has_text_and_html(monkeypatch):
    sent = []

    class FakeSMTP:
        def __init__(self, host, port, timeout):  # noqa: ANN001
            self.address = (host, port)

        def __enter__(self):  # noqa: ANN204
            return self

        def __exit__(self, *exc):  # noqa: ANN002, ANN204
            return False

        def send_message(self, msg):  # noqa: ANN001, ANN202
            sent.append((self.address, msg))

    monkeypatch.setattr("app.modules.na.providers.smtplib.SMTP", FakeSMTP)
    SmtpEmailProvider("localhost", 1025, "Ne3meh <no-reply@ne3meh.local>").send(
        "org@test.example", email_text("ACCOUNT_APPROVED", {}, "EN", "Al-Amal"))
    [(address, msg)] = sent
    assert address == ("localhost", 1025) and msg["To"] == "org@test.example"
    assert msg["Subject"] == "Your Ne3meh account is approved"
    assert [p.get_content_type() for p in msg.iter_parts()] == ["text/plain", "text/html"]


def test_fr_bia_04_push_text_both_languages():
    assert push_text("ACCOUNT_APPROVED", {}, "EN") == ("Your account was approved", "")
    assert push_text("ACCOUNT_APPROVED", {}, "AR")[0] == "تمت الموافقة على حسابك"
    assert push_text("PROPOSAL_CANCELLED", {"reason": "OFFER_EDITED"}, "EN")[1] == "Reason: The offer was edited"
    assert push_text("UNKNOWN", {}, "EN")[0] == "You have a new notification"
    with pytest.raises(ValueError):
        email_text("NEW_MESSAGE", {}, "EN", "x")  # GR-15: no email template
