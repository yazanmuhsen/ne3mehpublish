"""Module 2.11: FR-AM-01…06 and the Part I §6 settings. Clock: 2026-11-21 09:00 UTC (Amman 12:00)."""

from __future__ import annotations

import uuid

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.audit import AdminActionLog
from app.core.auth.models import AccountStatus
from app.core.auth.models import Category as OrgCategory
from app.core.db import get_engine, new_session
from app.core.settings import PlatformSettingLog
from app.modules.na.models import Notification
from app.modules.thc.models import DonationProgress
from tests.am.conftest import by_charity, completed, donation, report_donation, review, settings_body
from tests.cnm.conftest import tick
from tests.conftest import login, make_account
from tests.dcc.conftest import code


def _notes(event: str) -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event)).scalars())


def _actions(action: str) -> list[AdminActionLog]:
    with new_session() as s:
        return list(s.execute(select(AdminActionLog).where(AdminActionLog.action == action)).scalars())


# ---- home and search (FR-AM-01/06) --------------------------------------------------------------------------------------


def test_fr_am_01_the_home_shows_live_counts_under_review_with_age_and_the_last_actions(client, donor, charity, admin, ai):
    make_account(category=OrgCategory.BUSINESS, status=AccountStatus.PENDING, name="Pending Shop")
    active = donation(client, donor, charity)
    report_donation(client, charity[1], active)
    ur = donation(client, donor, charity)
    client.post(f"/api/v1/donations/{ur}/confirmations", headers=charity[1], json={"answer": "DID_NOT_HAPPEN", "reason": "Nobody came."})
    tick()
    client.post("/api/v1/admin/placements", headers=admin[1], json={"organization_id": str(donor[0].id), "label": "FEATURED",
                                                                     "start_date": "2026-11-21", "end_date": "2026-11-22"})
    d = client.get("/api/v1/admin/dashboard", headers=admin[1]).json()["dashboard"]
    assert (d["pending_registrations"], d["pending_change_requests"], d["unresolved_reports"], d["active_donations"]) == (1, 0, 1, 2)
    assert [x["id"] for x in d["under_review_donations"]] == [ur]
    assert d["under_review_donations"][0]["under_review_age_hours"] == 0 and d["under_review_donations"][0]["highlight"] is False
    assert d["recent_actions"][0]["action"] == "PLACEMENT_CREATED" and d["recent_actions"][0]["admin_name"] == "Admin One"
    assert len(d["recent_actions"]) <= 20
    assert client.get("/api/v1/admin/dashboard", headers=charity[1]).status_code == 403


def test_fr_am_01_06_organization_search_by_name_any_case_with_type_category_and_status(client, donor, charity, admin):
    arabic = make_account(category=OrgCategory.CHARITY, name="جمعية الخير الخيرية")
    make_account(category=OrgCategory.SCHOOL, status=AccountStatus.PENDING, name="Khair Model School")

    def ids(**params):  # noqa: ANN003, ANN202
        r = client.get("/api/v1/admin/accounts", headers=admin[1], params=params)
        assert r.status_code == 200, r.text
        return {x["name"] for x in r.json()["items"]}

    assert ids(q="KHAIR") == {"Al-Khair Charity", "Khair Model School"}  # case-insensitive
    assert ids(q="الخير") == {"جمعية الخير الخيرية"}
    assert ids(q="khair", org_type="RECEIVER") == {"Al-Khair Charity"}
    assert ids(q="khair", category="SCHOOL", status="PENDING") == {"Khair Model School"}
    assert client.get(f"/api/v1/admin/accounts/{arabic.id}", headers=admin[1]).status_code == 200  # FR-AM-06: the 2.1 page


# ---- report queue (FR-AM-02/03) -----------------------------------------------------------------------------------------


def test_fr_am_02_03_donation_report_notes_investigate_resolve_and_both_sides_notified(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    rep = report_donation(client, charity[1], did)
    base = f"/api/v1/admin/reports/{rep['id']}"
    assert client.post(f"{base}/notes", headers=admin[1], json={"body": "  "}).json()["error"]["fields"][0]["code"] == "FIELD_REQUIRED"
    r = client.post(f"{base}/notes", headers=admin[1], json={"body": "Called the donor; waiting for photos."})
    assert r.status_code == 201
    assert [(n["admin_name"], n["body"]) for n in r.json()["report"]["notes"]] == [("Admin One", "Called the donor; waiting for photos.")]
    tick()
    assert client.post(f"{base}/investigate", headers=admin[1]).json()["report"]["status"] == "UNDER_INVESTIGATION"
    again = client.post(f"{base}/investigate", headers=admin[1])
    assert (again.status_code, again.json()["error"]["current_status"]) == (409, "UNDER_INVESTIGATION")
    tick()
    assert client.post(f"{base}/resolve", headers=admin[1], json={"resolution_text": ""}).status_code == 400
    done = client.post(f"{base}/resolve", headers=admin[1], json={"resolution_text": "The donor delivers tomorrow at 10:00."})
    assert (done.json()["report"]["status"], done.json()["report"]["resolution_text"]) == ("RESOLVED", "The donor delivers tomorrow at 10:00.")
    assert {n.recipient_id for n in _notes("REPORT_RESOLVED")} == {charity[0].id, donor[0].id}  # reporter and the other party
    detail = client.get(base, headers=admin[1]).json()
    assert [h["event"] for h in detail["report"]["status_history"]] == ["FILED", "INVESTIGATING", "RESOLVED"]
    assert detail["report"]["donation_id"] == did and detail["review"] is None
    assert client.post(f"{base}/resolve", headers=admin[1], json={"resolution_text": "x"}).json()["error"]["current_status"] == "RESOLVED"
    assert [a.action for a in _actions("REPORT_NOTE_ADDED") + _actions("REPORT_INVESTIGATING") + _actions("REPORT_RESOLVED")] == [
        "REPORT_NOTE_ADDED", "REPORT_INVESTIGATING", "REPORT_RESOLVED"]
    with pytest.raises(DBAPIError), get_engine().begin() as conn:
        conn.execute(text("UPDATE report_note SET body = 'changed'"))  # append-only
    assert client.post(f"{base}/notes", headers=charity[1], json={"body": "x"}).status_code == 403


def test_fr_am_02_03_a_review_report_opens_the_review_and_resolving_notifies_reporter_and_author(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    rep = client.post(f"/api/v1/reviews/{rid}/reports", headers=donor2[1], json={"client_request_id": "7f1c7c1c-5d9e-4b55-9d3c-0b3c0a9d8f11",
                                                                                 "reason": "Unfair."}).json()["report"]
    tick()
    queue = client.get("/api/v1/admin/reports", headers=admin[1], params={"type": "REVIEW"}).json()
    assert [x["id"] for x in queue["items"]] == [rep["id"]]
    detail = client.get(f"/api/v1/admin/reports/{rep['id']}", headers=admin[1]).json()
    assert detail["review"]["id"] == rid
    client.post(f"/api/v1/admin/reports/{rep['id']}/resolve", headers=admin[1], json={"resolution_text": "No rule broken."})
    assert {n.recipient_id for n in _notes("REPORT_RESOLVED")} == {donor2[0].id, charity[0].id}  # reporter and the review's author
    assert client.get(f"/api/v1/organizations/{donor[0].id}/reviews", headers=donor2[1]).json()["total"] == 1  # the review stays


# ---- action log (FR-AM-04) ----------------------------------------------------------------------------------------------


def test_fr_am_04_the_action_log_lists_every_administrator_write_with_filters(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    rep = report_donation(client, charity[1], did)
    client.post(f"/api/v1/admin/reports/{rep['id']}/investigate", headers=admin[1])
    tick()
    client.post("/api/v1/admin/placements", headers=admin[1], json={"organization_id": str(donor[0].id), "label": "FEATURED",
                                                                     "start_date": "2026-11-21", "end_date": "2026-11-22"})
    log = client.get("/api/v1/admin/action-log", headers=admin[1]).json()
    assert [x["action"] for x in log["items"]][:2] == ["PLACEMENT_CREATED", "REPORT_INVESTIGATING"]  # newest first
    assert {x["action"] for x in client.get("/api/v1/admin/action-log", headers=admin[1], params={"target_type": "report"}).json()["items"]} == {
        "REPORT_INVESTIGATING"}
    assert client.get("/api/v1/admin/action-log", headers=admin[1], params={"action": "placement"}).json()["total"] == 1
    assert client.get("/api/v1/admin/action-log", headers=admin[1], params={"target_id": rep["id"]}).json()["total"] == 1
    assert client.get("/api/v1/admin/action-log", headers=admin[1], params={"admin_id": str(admin[0].id)}).json()["total"] == 2
    assert client.get("/api/v1/admin/action-log", headers=admin[1], params={"from": "2026-11-22"}).json()["total"] == 0
    bad = client.get("/api/v1/admin/action-log", headers=admin[1], params={"from": "2026-11-22", "to": "2026-11-21"})
    assert bad.json()["error"]["fields"][0] == {"field": "to", "code": "VALUE_OUT_OF_RANGE"}


# ---- monitoring (FR-AM-05) ----------------------------------------------------------------------------------------------


def test_fr_am_05_monitoring_for_a_period(client, donor, charity, admin, ai):
    make_account(category=OrgCategory.SCHOOL, name="Model School")
    completed(client, donor, charity)
    donation(client, donor, charity)
    m = client.get("/api/v1/admin/monitoring", headers=admin[1], params={"from": "2026-11-01", "to": "2026-11-30"}).json()["monitoring"]
    assert (m["accounts_active"], m["offers_created"], m["requests_created"]) == (2, 2, 2)  # donor and charity logged in; the school did not
    assert {r["category"]: r["count"] for r in m["new_registrations"]} == {"BUSINESS": 1, "CHARITY": 1, "SCHOOL": 1}
    assert (m["donations_confirmed"], m["donations_completed"], m["completion_rate"]) == (2, 1, 0.5)
    empty = client.get("/api/v1/admin/monitoring", headers=admin[1], params={"from": "2026-10-01", "to": "2026-10-31"}).json()["monitoring"]
    assert (empty["offers_created"], empty["new_registrations"], empty["completion_rate"]) == (0, [], None)
    assert client.get("/api/v1/admin/monitoring", headers=admin[1], params={"from": "2026-11-01"}).status_code == 400
    assert client.get("/api/v1/admin/monitoring", headers=donor[1], params={"from": "2026-11-01", "to": "2026-11-30"}).status_code == 403


# ---- settings (Part I §6) -----------------------------------------------------------------------------------------------


def test_part1_s6_settings_version_checked_logged_with_old_and_new_values(client, donor, admin):
    s = client.get("/api/v1/admin/settings", headers=admin[1]).json()["settings"]
    assert (s["collection_reminder_first_hours"], s["no_arrangement_limit_hours"], s["ranking_weights"]["completed"], s["version"]) == (24, 168, 30, 1)
    r = client.put("/api/v1/admin/settings", headers=admin[1], json=settings_body(collection_reminder_first_hours=12, tag_reassessment_schedule="WEEKLY"))
    assert (r.status_code, r.json()["settings"]["version"], r.json()["settings"]["collection_reminder_first_hours"]) == (200, 2, 12)
    with new_session() as ses:
        logs = ses.execute(select(PlatformSettingLog.field_name, PlatformSettingLog.old_value, PlatformSettingLog.new_value)
                           .order_by(PlatformSettingLog.field_name)).all()
        assert logs == [("collection_reminder_first_hours", 24, 12), ("tag_reassessment_schedule", "MONTHLY", "WEEKLY")]
    assert len(_actions("SETTINGS_CHANGED")) == 1
    hist = client.get("/api/v1/admin/settings/history", headers=admin[1]).json()["items"][0]
    assert (hist["version_after"], hist["actor_name"], len(hist["changes"])) == (2, "Admin One", 2)
    noop = client.put("/api/v1/admin/settings", headers=admin[1], json=settings_body(collection_reminder_first_hours=12,
                                                                                    tag_reassessment_schedule="WEEKLY", expected_version=2))
    assert noop.json()["settings"]["version"] == 2
    stale = client.put("/api/v1/admin/settings", headers=admin[1], json=settings_body(expected_version=1))
    assert (stale.status_code, code(stale), stale.json()["error"]["current_version"]) == (409, "SETTINGS_CHANGED", 2)
    for over, field, fcode in (
        ({"ranking_weights": {"completed": 40, "estimated_kg": 30, "consistency": 20, "rating": 20}}, "ranking_weights", "WEIGHTS_TOTAL_INVALID"),
        ({"under_review_limit_hours": 24}, "under_review_limit_hours", "VALUE_OUT_OF_RANGE"),
        ({"lockout_minutes": 4}, "lockout_minutes", "VALUE_OUT_OF_RANGE"),
        ({"no_arrangement_limit_hours": 721}, "no_arrangement_limit_hours", "VALUE_OUT_OF_RANGE"),
        ({"max_active_placements": 21}, "max_active_placements", "VALUE_OUT_OF_RANGE"),
        ({"tag_reassessment_schedule": "HOURLY"}, "tag_reassessment_schedule", "INVALID_FORMAT"),
    ):
        bad = client.put("/api/v1/admin/settings", headers=admin[1], json=settings_body(expected_version=2, **over))
        assert (bad.status_code, bad.json()["error"]["fields"][0]) == (400, {"field": field, "code": fcode}), over
    assert client.put("/api/v1/admin/settings", headers=donor[1], json=settings_body()).status_code == 403


def test_part1_s6_timer_settings_apply_to_donations_confirmed_afterwards(client, donor, charity, admin, ai):
    before = donation(client, donor, charity)
    client.put("/api/v1/admin/settings", headers=admin[1], json=settings_body(collection_reminder_first_hours=12, no_arrangement_limit_hours=72))
    tick()
    after = donation(client, donor, charity)
    with new_session() as s:
        old = s.get(DonationProgress, uuid.UUID(before))
        new = s.get(DonationProgress, uuid.UUID(after))
        assert (old.cfg_reminder_first_hours, old.cfg_no_arrangement_hours) == (24, 168)  # kept from its confirmation
        assert (new.cfg_reminder_first_hours, new.cfg_no_arrangement_hours) == (12, 72)


def test_fr_am_02_04_05_administrator_endpoints_refuse_organizations(client, donor, admin):
    pending = make_account(category=OrgCategory.CHARITY, status=AccountStatus.PENDING, name="Pending Charity")
    for path in ("/api/v1/admin/dashboard", "/api/v1/admin/reports", "/api/v1/admin/action-log", "/api/v1/admin/settings",
                 "/api/v1/admin/settings/history"):
        assert client.get(path, headers=donor[1]).status_code == 403, path
        assert client.get(path, headers=login(client, pending)).status_code == 403, path
