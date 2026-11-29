"""Expiry (PFR-CNM-03, GR-09, T8), matchability and visibility (PFR-CNM-02/03), logs (GR-10)."""

from __future__ import annotations

import uuid
from datetime import date

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.auth.models import Account, AccountStatus, Category as OrgCategory, Role
from app.core.db import new_session, unit_of_work
from app.core.jobs.scheduler import registered_tasks
from app.modules.cnm import rules, stubs
from app.modules.cnm.jobs import expire_due_requests
from app.modules.cnm.models import Request, RequestStatusLog
from app.modules.na.models import Notification
from tests.cnm.conftest import apply, create, d, release, stored
from tests.conftest import login, make_account, set_status


def test_pfr_cnm_03_past_open_until_is_expired_on_every_read_before_the_job(client, charity, fixed_clock):
    acc, h = charity
    req = create(client, h, open_until=d(0))
    assert rules.is_matchable(stored(req["id"]), _account(acc.id), date(2026, 11, 21))  # open-until day itself
    fixed_clock.advance(days=1)
    h = login(client, acc)
    out = client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]
    assert (out["status"], out["allowed_actions"]) == ("EXPIRED", [])
    assert stored(req["id"]).status == "OPEN"  # the job has not run yet
    assert not rules.is_matchable(stored(req["id"]), _account(acc.id))
    with new_session() as s:
        assert s.execute(select(Request.id).where(rules.active_request_clause(date(2026, 11, 22)))).first() is None


def test_pfr_cnm_03_job_records_t8_runs_p3_and_notifies(client, charity, matching, fixed_clock):
    acc, h = charity
    donor = make_account(category=OrgCategory.BUSINESS)
    matching.recipients = [donor.id]
    req = create(client, h, open_until=d(0))
    keep = create(client, h, open_until=d(5))
    fixed_clock.advance(days=1)
    assert expire_due_requests() == 1
    assert expire_due_requests() == 0  # idempotent
    with new_session() as s:
        assert s.get(Request, uuid.UUID(keep["id"])).status == "OPEN"
        log = s.execute(select(RequestStatusLog).where(RequestStatusLog.event == "EXPIRED")).scalar_one()
        notes = {(n.recipient_id, n.event_code, n.target_type) for n in s.execute(select(Notification)).scalars()}
    assert stored(req["id"]).status == "EXPIRED"
    assert (log.from_status, log.actor_type, log.actor_id) == ("OPEN", "SYSTEM", None)
    assert matching.p3[-1] == (uuid.UUID(req["id"]), "REQUEST_EXPIRED")
    assert notes == {(acc.id, "REQUEST_EXPIRED", "REQUEST"), (donor.id, "PROPOSAL_CANCELLED", "REQUEST")}


def test_pfr_cnm_03_matched_requests_do_not_expire(client, charity, offer, fixed_clock):
    acc, h = charity
    req = create(client, h, open_until=d(0))
    apply(req["id"], offer["id"], "8")
    fixed_clock.advance(days=3)
    assert expire_due_requests() == 0
    h = login(client, acc)
    assert client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]["status"] == "MATCHED"


def test_pfr_cnm_03_expiry_runs_hourly_in_amman():
    task = registered_tasks()["cnm_request_expiry_hourly"]
    assert str(task.trigger.timezone) == "Asia/Amman"
    assert {f.name: str(f) for f in task.trigger.fields}["minute"] == "10"


def _account(account_id: uuid.UUID) -> Account:
    with new_session() as s:
        return s.get(Account, account_id)


def test_pfr_cnm_03_restricted_owner_or_nothing_remaining_is_not_matchable(client, charity, offer):
    acc, h = charity
    req = create(client, h)
    today = date(2026, 11, 21)
    assert rules.is_matchable(stored(req["id"]), _account(acc.id), today)
    with new_session() as s:
        assert s.execute(select(Request.id).where(rules.active_request_clause(today))).scalar_one() == uuid.UUID(req["id"])
    set_status(acc.id, AccountStatus.SUSPENDED)  # hidden without a status change (GR-03)
    assert not rules.is_matchable(stored(req["id"]), _account(acc.id), today)
    with new_session() as s:
        assert s.execute(select(Request.id).where(rules.active_request_clause(today))).first() is None
    assert stored(req["id"]).status == "OPEN"


def test_pfr_cnm_02_visibility(client, charity, donor, offer, monkeypatch):
    _, h = charity
    req = create(client, h)
    r = stored(req["id"])
    other_donor = make_account(category=OrgCategory.BUSINESS)
    other_charity = make_account(category=OrgCategory.CHARITY)
    admin = make_account(role=Role.ADMIN)
    with new_session() as s:
        see = lambda acc_id: rules.request_visibility(s, s.get(Account, acc_id), r)  # noqa: E731
        assert see(charity[0].id) == see(admin.id) == rules.Visibility.ADDRESS
        assert see(donor[0].id) == see(other_donor.id) == see(other_charity.id) == rules.Visibility.NONE
        monkeypatch.setattr(stubs, "is_involved_in_request", lambda session, account_id, request_id: account_id == other_donor.id)
        assert see(other_donor.id) == rules.Visibility.PUBLIC  # has or had a proposal (P7)
    mid, _ = apply(req["id"], offer["id"], "3")
    with new_session() as s:
        assert rules.request_visibility(s, s.get(Account, donor[0].id), r) == rules.Visibility.ADDRESS  # matched donor
    release(mid)
    with new_session() as s:
        assert rules.request_visibility(s, s.get(Account, donor[0].id), r) == rules.Visibility.NONE
        public = rules.request_public_out(s, r)
    assert not set(public) & {"address_text", "latitude", "longitude", "owner_id", "phone", "email"}
    assert (public["quantity"], public["remaining_quantity"]) == ("8.00", "8.00")


def test_gr_10_request_logs_are_append_only(client, charity):
    _, h = charity
    req = create(client, h)
    client.patch(f"/api/v1/requests/{req['id']}", headers=h, json={"expected_version": 1, "notes": "n"})
    for table in ("request_status_log", "request_edit", "request_edit_change"):
        with pytest.raises(DBAPIError, match="append-only"), unit_of_work() as uow:
            uow.session.execute(text(f"DELETE FROM {table}"))
