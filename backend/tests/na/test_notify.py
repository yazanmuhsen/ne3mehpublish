"""Internal API: the catalogue, notify and send_account_email (FR-NA-01/02/04/06, GR-07, GR-15, ED-12, D-34)."""

from __future__ import annotations

import uuid
from datetime import date

import pytest
from sqlalchemy import func, select

from app.core.auth.models import AccountStatus, Role
from app.core.db import new_session, unit_of_work
from app.modules.na import Channel, EventCode, channels, notify, send_account_email
from app.modules.na.models import EmailOutbox, Notification
from tests.conftest import make_account


def _count(model) -> int:  # noqa: ANN001
    with new_session() as s:
        return s.execute(select(func.count()).select_from(model)).scalar_one()


def _rows() -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).order_by(Notification.created_at)).scalars())


# ---- catalogue (DR §2.8, SD §12.2, Q-16) ---------------------------------------------------------------


def test_d_34_catalogue_has_every_event_including_new_message():
    assert len(EventCode) == 49  # 46 in-app + push, 3 email-only
    assert EventCode.NEW_MESSAGE in EventCode
    for code in ("PROPOSAL_CANCELLED", "MATCHED_OFFER_CANCELLED", "REQUEST_CLOSED_DONATION_CONTINUES", "DONATION_EXTENDED",
                 "REVIEW_RESTORED", "COLLECTION_REMINDER", "OPPORTUNITY_PUBLISHED", "COUNTERPARTY_UNAVAILABLE"):
        assert code in EventCode.__members__


def test_gr_15_fr_na_01_fr_na_06_channels_per_event():
    everything = {Channel.EMAIL, Channel.IN_APP, Channel.PUSH}
    for e in (EventCode.ACCOUNT_APPROVED, EventCode.ACCOUNT_REJECTED, EventCode.ACCOUNT_REACTIVATED):
        assert channels(e) == everything
    for e in (EventCode.ACCOUNT_SUSPENDED, EventCode.ACCOUNT_DEACTIVATED, EventCode.PASSWORD_RESET):
        assert channels(e) == {Channel.EMAIL}
    email_events = [e for e in EventCode if Channel.EMAIL in channels(e)]
    assert len(email_events) == 6  # email only for account events and password reset
    for e in EventCode:
        if e not in email_events:
            assert channels(e) == {Channel.IN_APP, Channel.PUSH}, e


def test_d_34_app_catalogue_matches_backend():
    """The first app's event list (mobile_legacy, event_titles.dart) is the same catalogue minus the email-only events."""
    import pathlib
    import re

    dart = pathlib.Path(__file__).resolve().parents[3] / "mobile_legacy/lib/features/na/event_titles.dart"
    app_codes = set(re.findall(r"'([A-Z_]+)' => l\.notif", dart.read_text(encoding="utf-8")))
    assert app_codes == {e.value for e in EventCode if Channel.IN_APP in channels(e)}


def test_d_34_team_app_catalogue_matches_backend():
    """The team's app (mobile/, core/messages.dart eventTexts) has a title for exactly the in-app events."""
    import pathlib
    import re

    dart = pathlib.Path(__file__).resolve().parents[3] / "mobile/lib/core/messages.dart"
    text = dart.read_text(encoding="utf-8")
    block = text[text.index("eventTexts = {") :]
    block = block[: block.index("};")]
    app_codes = set(re.findall(r"'([A-Z_0-9]+)': \(", block))
    assert app_codes == {e.value for e in EventCode if Channel.IN_APP in channels(e)}


# ---- notify ------------------------------------------------------------------------------------------------


def test_fr_na_01_notify_writes_one_row_per_recipient():
    a, b = make_account(), make_account()
    target = uuid.uuid4()
    with unit_of_work() as uow:
        written = notify(uow.session, [a.id, b.id, a.id], EventCode.MATCH_CONFIRMED, {"on": date(2026, 12, 1)}, ("MATCH", target))
    assert written == 2
    rows = _rows()
    assert {r.recipient_id for r in rows} == {a.id, b.id}
    assert all(r.push_status == "PENDING" and r.read_at is None and r.target_type == "MATCH" and r.target_id == target for r in rows)
    assert rows[0].params == {"on": "2026-12-01"}  # stored as JSON
    assert rows[0].dedupe_key == f"MATCH_CONFIRMED:{target}"


def test_fr_na_03_ed_12_reminder_written_once_per_key():
    a = make_account()
    t = uuid.uuid4()
    with unit_of_work() as uow:
        assert notify(uow.session, [a.id], EventCode.COLLECTION_REMINDER, {}, ("MATCH", t), dedupe_extra="24") == 1
        assert notify(uow.session, [a.id], EventCode.COLLECTION_REMINDER, {}, ("MATCH", t), dedupe_extra="24") == 0
        assert notify(uow.session, [a.id], EventCode.COLLECTION_REMINDER, {}, ("MATCH", t), dedupe_extra="2") == 1
    assert _count(Notification) == 2


def test_fr_na_02_nothing_for_suspended_or_deactivated_recipients():
    ok = make_account()
    suspended = make_account(status=AccountStatus.SUSPENDED)
    deactivated = make_account(status=AccountStatus.DEACTIVATED)
    with unit_of_work() as uow:
        assert notify(uow.session, [ok.id, suspended.id, deactivated.id], EventCode.NEW_MESSAGE, {}) == 1
    assert [r.recipient_id for r in _rows()] == [ok.id]


def test_fr_na_05_pending_rejected_and_admins_receive_in_app():
    ids = [make_account(status=AccountStatus.PENDING).id, make_account(status=AccountStatus.REJECTED).id,
           make_account(role=Role.ADMIN).id]
    with unit_of_work() as uow:
        assert notify(uow.session, ids, EventCode.DONATION_UNDER_REVIEW, {}) == 3


def test_gr_15_notify_refuses_email_only_events():
    a = make_account()
    for event in (EventCode.ACCOUNT_SUSPENDED, EventCode.ACCOUNT_DEACTIVATED, EventCode.PASSWORD_RESET):
        with pytest.raises(ValueError), unit_of_work() as uow:
            notify(uow.session, [a.id], event, {})
    assert _count(Notification) == 0


def test_gr_07_rolled_back_change_leaves_no_notification_or_email():
    a = make_account()
    with pytest.raises(RuntimeError), unit_of_work() as uow:
        notify(uow.session, [a.id], EventCode.MATCH_CONFIRMED, {})
        send_account_email(uow.session, a.id, EventCode.ACCOUNT_APPROVED, {})
        raise RuntimeError("the business change fails")
    assert _count(Notification) == 0 and _count(EmailOutbox) == 0


def test_fr_na_04_1_change_notification_keeps_previous_and_new_values():
    a = make_account()
    params = {"previous": {"name": "Al-Amal Restaurant"}, "new": {"name": "Al-Amal Foods"}}
    with unit_of_work() as uow:
        notify(uow.session, [a.id], EventCode.CHANGE_REQUEST_APPROVED, params, ("PROFILE_CHANGE_REQUEST", uuid.uuid4()))
    assert _rows()[0].params == params


def test_unknown_event_code_refused():
    a = make_account()
    with pytest.raises(ValueError), unit_of_work() as uow:
        notify(uow.session, [a.id], "SOMETHING_ELSE", {})


# ---- send_account_email -------------------------------------------------------------------------------------


def test_gr_15_account_email_only_for_account_events_and_reset():
    a = make_account()
    with pytest.raises(ValueError), unit_of_work() as uow:
        send_account_email(uow.session, a.id, EventCode.NEW_MESSAGE, {})
    with unit_of_work() as uow:
        for e in (EventCode.ACCOUNT_APPROVED, EventCode.ACCOUNT_REJECTED, EventCode.ACCOUNT_REACTIVATED,
                  EventCode.ACCOUNT_SUSPENDED, EventCode.ACCOUNT_DEACTIVATED, EventCode.PASSWORD_RESET):
            assert send_account_email(uow.session, a.id, e, {}) is True
    assert _count(EmailOutbox) == 6


def test_fr_na_02_account_emails_reach_suspended_and_deactivated_accounts():
    s, d = make_account(status=AccountStatus.SUSPENDED), make_account(status=AccountStatus.DEACTIVATED)
    with unit_of_work() as uow:
        assert send_account_email(uow.session, s.id, EventCode.ACCOUNT_SUSPENDED, {"reason": "x"}) is True
        assert send_account_email(uow.session, d.id, EventCode.ACCOUNT_DEACTIVATED, {"reason": "y"}) is True


def test_ed_12_account_email_deduplicated():
    a = make_account()
    with unit_of_work() as uow:
        assert send_account_email(uow.session, a.id, EventCode.ACCOUNT_REJECTED, {}, dedupe_extra="log-1") is True
        assert send_account_email(uow.session, a.id, EventCode.ACCOUNT_REJECTED, {}, dedupe_extra="log-1") is False
        assert send_account_email(uow.session, a.id, EventCode.ACCOUNT_REJECTED, {}, dedupe_extra="log-2") is True
    assert _count(EmailOutbox) == 2
