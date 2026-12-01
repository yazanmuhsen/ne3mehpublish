"""Module 2.16: FR-USVR-01…12, AC-USVR-01/02. Clock: 2026-11-21 09:00 UTC = 12:00 in Amman."""

from __future__ import annotations

import threading
import uuid
from datetime import UTC, datetime

from sqlalchemy import select

from app.core.auth.models import Account, AccountStatus
from app.core.db import new_session
from app.core.errors import AppError
from app.core.permissions import Principal
from app.modules.na.models import Notification
from app.modules.usvr import service
from app.modules.usvr.models import Application, ApplicationStatusLog, OpportunityEdit, OpportunityStatusLog
from tests.cnm.conftest import tick
from tests.conftest import set_status
from tests.dcc.conftest import code
from tests.usvr.conftest import apply, body, decide, publish, set_participants, set_pin


def _notes(event: str) -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event)).scalars())


def _opp(client, h, opp_id):  # noqa: ANN001, ANN201
    r = client.get(f"/api/v1/opportunities/{opp_id}", headers=h)
    return r


def _field(r) -> dict:  # noqa: ANN001
    return r.json()["error"]["fields"][0]


def _principal(account_id) -> Principal:  # noqa: ANN001
    with new_session() as s:
        return Principal.of(s.get(Account, account_id), uuid.uuid4())


# ---- create (FR-USVR-01/02) ---------------------------------------------------------------------------------------------


def test_fr_usvr_01_02_a_charity_publishes_an_open_opportunity_and_providers_are_notified(client, charity, school, independent, donor):
    o = publish(client, charity[1], required_skills="  First aid  ")
    assert (o["status"], o["accepted_participants"], o["version"], o["minimum_age"], o["required_skills"]) == ("OPEN", 0, 1, 14, "First aid")
    assert (o["date"], o["start_time"], o["end_time"], o["charity"]["id"]) == ("2026-11-28", "09:00", "13:00", str(charity[0].id))
    assert {n.recipient_id for n in _notes("OPPORTUNITY_PUBLISHED")} == {school[0].id, independent[0].id}
    crid = str(uuid.uuid4())
    first = client.post("/api/v1/opportunities", headers=charity[1], json=body(client_request_id=crid))
    again = client.post("/api/v1/opportunities", headers=charity[1], json=body(client_request_id=crid))
    assert (first.status_code, again.status_code, again.json()["opportunity"]["id"]) == (201, 200, first.json()["opportunity"]["id"])
    for over, field in (({"title": "Food"}, "title"), ({"end_time": "08:00"}, "end_time"), ({"date": "2026-11-20"}, "date"),
                        ({"volunteers_needed": 501}, "volunteers_needed"), ({"minimum_age": 4}, "minimum_age"),
                        ({"required_skills": "x" * 301}, "required_skills"), ({"latitude": 95}, "latitude"),
                        ({"responsibilities": " "}, "responsibilities")):
        r = client.post("/api/v1/opportunities", headers=charity[1], json=body(**over))
        assert (r.status_code, _field(r)["field"]) == (400, field), over
    assert client.post("/api/v1/opportunities", headers=donor[1], json=body()).status_code == 403
    assert client.post("/api/v1/opportunities", headers=school[1], json=body()).status_code == 403


# ---- browse (FR-USVR-04) ------------------------------------------------------------------------------------------------


def test_fr_usvr_04_providers_browse_open_future_opportunities_soonest_first_with_search_dates_and_distance(client, charity, charity2, school, donor):
    later = publish(client, charity[1], title="Winter clothes sorting", date="2026-11-30")
    sooner = publish(client, charity[1], date="2026-11-25", latitude=32.5, longitude=36.5)
    publish(client, charity[1], title="Started already today", date="2026-11-21", start_time="10:00", end_time="14:00")  # 12:00 now
    publish(client, charity2[1], title="Later today by another charity", date="2026-11-21", start_time="15:00", end_time="17:00")
    items = client.get("/api/v1/opportunities", headers=school[1]).json()["items"]
    assert [i["title"] for i in items] == ["Later today by another charity", "Food parcel packing day", "Winter clothes sorting"]
    assert items[0]["approx_distance_km"] is None  # no pin: no distance
    assert [i["id"] for i in client.get("/api/v1/opportunities", headers=school[1], params={"q": "WINTER"}).json()["items"]] == [later["id"]]
    ranged = client.get("/api/v1/opportunities", headers=school[1], params={"from": "2026-11-24", "to": "2026-11-26"}).json()["items"]
    assert [i["id"] for i in ranged] == [sooner["id"]]
    assert client.get("/api/v1/opportunities", headers=school[1], params={"max_distance_km": 5}).json()["total"] == 3  # ignored without a pin
    set_pin(school[0].id, 31.99, 35.87)
    near = client.get("/api/v1/opportunities", headers=school[1], params={"max_distance_km": 5}).json()["items"]
    assert sooner["id"] not in [i["id"] for i in near] and near[0]["approx_distance_km"] is not None
    bad = client.get("/api/v1/opportunities", headers=school[1], params={"from": "2026-11-26", "to": "2026-11-24"})
    assert _field(bad) == {"field": "to", "code": "VALUE_OUT_OF_RANGE"}
    set_status(charity2[0].id, AccountStatus.SUSPENDED)
    assert "Later today by another charity" not in [i["title"] for i in client.get("/api/v1/opportunities", headers=school[1]).json()["items"]]
    assert client.get("/api/v1/opportunities", headers=donor[1]).status_code == 403


# ---- apply (FR-USVR-06, AC-USVR-01) -------------------------------------------------------------------------------------


def test_fr_usvr_06_application_rules(client, charity, school, admin):
    o = publish(client, charity[1], volunteers_needed=10)
    for over, field in (({"declaration_accepted": False}, "declaration_accepted"), ({"contact_phone": "07-9"}, "contact_phone"),
                        ({"contact_name": "R"}, "contact_name"), ({"note": "x" * 501}, "note")):
        r = apply(client, school[1], o["id"], 5, **over)
        assert (r.status_code, _field(r)["field"]) == (400, field), over
    assert _field(apply(client, school[1], o["id"], 11)) == {"field": "participant_count", "code": "VALUE_OUT_OF_RANGE"}
    crid = str(uuid.uuid4())
    r = apply(client, school[1], o["id"], 10, client_request_id=crid, note="Grade 11 with two teachers.")
    assert (r.status_code, r.json()["application"]["status"], r.json()["application"]["counterpart_contact"]) == (201, "PENDING", None)
    assert apply(client, school[1], o["id"], 10, client_request_id=crid).status_code == 200  # repeat (GR-08)
    again = apply(client, school[1], o["id"], 3)
    assert (again.status_code, code(again)) == (409, "ALREADY_EXISTS")
    assert [n.recipient_id for n in _notes("APPLICATION_RECEIVED")] == [charity[0].id]
    with new_session() as s:
        a = s.execute(select(Application)).scalar_one()
        assert (a.contact_name, a.contact_phone, a.declaration_accepted) == ("Rana Haddad", "+962776661234", True)  # no participant data


def test_fr_usvr_06_no_application_for_filled_cancelled_or_started(client, charity, school, independent):
    filled = publish(client, charity[1], volunteers_needed=5)
    a = apply(client, independent[1], filled["id"], 5).json()["application"]
    decide(client, charity[1], a["id"])
    r = apply(client, school[1], filled["id"], 3)
    assert (r.status_code, r.json()["error"]["current_status"]) == (409, "FILLED")
    cancelled = publish(client, charity[1])
    client.post(f"/api/v1/opportunities/{cancelled['id']}/cancel", headers=charity[1], json={"reason": "Venue closed."})
    assert apply(client, school[1], cancelled["id"], 3).status_code == 404  # no longer visible to someone who did not apply
    started = publish(client, charity[1], date="2026-11-21", start_time="11:00", end_time="15:00")
    assert apply(client, school[1], started["id"], 3).status_code == 404  # started: out of browse and detail for non-applicants


def test_ac_usvr_01_independent_needs_at_least_five_and_no_more_than_its_count(client, charity, independent):
    o = publish(client, charity[1])
    set_participants(independent[0].id, 4)
    r = apply(client, independent[1], o["id"], 4)
    assert (r.status_code, code(r)) == (400, "PARTICIPANTS_BELOW_MINIMUM")
    set_participants(independent[0].id, 6)
    assert code(apply(client, independent[1], o["id"], 3)) == "PARTICIPANTS_BELOW_MINIMUM"
    assert _field(apply(client, independent[1], o["id"], 7)) == {"field": "participant_count", "code": "VALUE_OUT_OF_RANGE"}
    assert apply(client, independent[1], o["id"], 6).status_code == 201


# ---- decide / withdraw (FR-USVR-07, AC-USVR-02) -------------------------------------------------------------------------


def test_ac_usvr_02_twelve_and_eight_fill_twenty_and_a_withdrawal_reopens(client, charity, school, independent):
    o = publish(client, charity[1], volunteers_needed=20)
    s_app = apply(client, school[1], o["id"], 12).json()["application"]
    i_app = apply(client, independent[1], o["id"], 8, contact_name="Lina Nasser", contact_phone="+962799991234").json()["application"]
    assert decide(client, charity[1], s_app["id"]).json()["application"]["status"] == "ACCEPTED"
    assert _opp(client, charity[1], o["id"]).json()["opportunity"]["status"] == "OPEN"
    r = decide(client, charity[1], i_app["id"])
    assert r.json()["application"]["counterpart_contact"] == {"name": "Lina Nasser", "phone": "+962799991234"}  # the provider's contact
    detail = _opp(client, charity[1], o["id"]).json()["opportunity"]
    assert (detail["status"], detail["accepted_participants"]) == ("FILLED", 20)
    mine = client.get("/api/v1/applications/mine", headers=independent[1]).json()["items"][0]
    with new_session() as s:
        c = s.get(Account, charity[0].id)
        assert mine["counterpart_contact"] == {"name": c.contact_person_name, "phone": c.phone}  # the charity's profile contact
    w = client.post(f"/api/v1/applications/{i_app['id']}/withdraw", headers=independent[1])
    assert (w.status_code, w.json()["application"]["status"]) == (200, "WITHDRAWN")
    assert _opp(client, charity[1], o["id"]).json()["opportunity"]["status"] == "OPEN"
    assert [n.recipient_id for n in _notes("APPLICATION_WITHDRAWN")] == [charity[0].id]
    assert {n.recipient_id for n in _notes("APPLICATION_ACCEPTED")} == {school[0].id, independent[0].id}
    with new_session() as s:
        events = s.execute(select(OpportunityStatusLog.event, OpportunityStatusLog.to_status).order_by(OpportunityStatusLog.created_at)).all()
        assert events == [("PUBLISHED", "OPEN"), ("ACCEPTED_APPLICATION", "FILLED"), ("WITHDRAWAL", "OPEN")]


def test_fr_usvr_07_over_capacity_needs_confirmation_reject_with_reason_and_decisions_only_once(client, charity, charity2, school, independent):
    o = publish(client, charity[1], volunteers_needed=10)
    a = apply(client, school[1], o["id"], 6).json()["application"]
    b = apply(client, independent[1], o["id"], 6).json()["application"]
    decide(client, charity[1], a["id"])
    over = decide(client, charity[1], b["id"])
    assert (over.status_code, code(over)) == (409, "CONFIRMATION_REQUIRED")
    assert decide(client, charity[1], b["id"], confirm_over_capacity=True).json()["application"]["status"] == "ACCEPTED"
    assert _opp(client, charity[1], o["id"]).json()["opportunity"]["accepted_participants"] == 12
    twice = decide(client, charity[1], a["id"], "reject", reason="x")
    assert (twice.status_code, twice.json()["error"]["current_status"]) == (409, "ACCEPTED")
    o2 = publish(client, charity[1])
    c = apply(client, school[1], o2["id"], 4).json()["application"]
    assert decide(client, charity2[1], c["id"]).status_code == 404  # not the owner
    r = decide(client, charity[1], c["id"], "reject", reason="  We need older volunteers.  ")
    assert (r.json()["application"]["status"], r.json()["application"]["decision_reason"]) == ("REJECTED", "We need older volunteers.")
    assert [n.recipient_id for n in _notes("APPLICATION_REJECTED")] == [school[0].id]


def test_fr_usvr_07_two_acceptances_at_the_same_moment_cannot_both_overfill(client, charity, school, independent):
    o = publish(client, charity[1], volunteers_needed=10)
    ids = [apply(client, h, o["id"], 6).json()["application"]["id"] for h in (school[1], independent[1])]
    p = _principal(charity[0].id)
    barrier, results = threading.Barrier(2), []

    def go(app_id: str) -> None:
        s = new_session()
        barrier.wait()
        try:
            results.append(service.decide(s, p, uuid.UUID(app_id), accept=True)["application"]["status"])
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(i,)) for i in ids]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == ["ACCEPTED", "CONFIRMATION_REQUIRED"]


def test_fr_usvr_07_withdraw_until_the_start_and_on_the_date_a_filled_stays_filled(client, charity, school, fixed_clock):
    today = publish(client, charity[1], volunteers_needed=5, date="2026-11-21", start_time="15:00", end_time="17:00")
    a = apply(client, school[1], today["id"], 5).json()["application"]
    decide(client, charity[1], a["id"])
    assert client.post(f"/api/v1/applications/{a['id']}/withdraw", headers=school[1]).status_code == 200
    assert _opp(client, charity[1], today["id"]).json()["opportunity"]["status"] == "FILLED"  # "before the date" only
    later = publish(client, charity[1], date="2026-11-21", start_time="13:00", end_time="14:00")
    b = apply(client, school[1], later["id"], 2).json()["application"]
    fixed_clock.set(datetime(2026, 11, 21, 10, 30, tzinfo=UTC))  # 13:30 in Amman: started
    from tests.conftest import login

    h = login(client, school[0])
    late = client.post(f"/api/v1/applications/{b['id']}/withdraw", headers=h)
    assert (late.status_code, code(late)) == (409, "INVALID_STATUS")


# ---- edit / cancel / complete (FR-USVR-09/10) ---------------------------------------------------------------------------


def test_fr_usvr_09_edit_before_the_date_with_version_needed_not_below_accepted_and_changes_notify(client, charity, school, independent):
    o = publish(client, charity[1], volunteers_needed=10)
    a = apply(client, school[1], o["id"], 6).json()["application"]
    decide(client, charity[1], a["id"])
    apply(client, independent[1], o["id"], 5)
    url = f"/api/v1/opportunities/{o['id']}"
    assert _field(client.patch(url, headers=charity[1], json={"expected_version": 1, "volunteers_needed": 5}))["field"] == "volunteers_needed"
    r = client.patch(url, headers=charity[1], json={"expected_version": 1, "volunteers_needed": 6, "start_time": "10:00"})
    assert (r.status_code, r.json()["opportunity"]["status"], r.json()["opportunity"]["version"]) == (200, "FILLED", 2)  # re-evaluated
    assert {n.recipient_id for n in _notes("OPPORTUNITY_CHANGED")} == {school[0].id, independent[0].id}  # pending and accepted
    stale = client.patch(url, headers=charity[1], json={"expected_version": 1, "title": "Another title"})
    assert (stale.status_code, code(stale), stale.json()["error"]["current_version"]) == (409, "OPPORTUNITY_CHANGED", 2)
    same = client.patch(url, headers=charity[1], json={"expected_version": 2, "volunteers_needed": 6})
    assert same.json()["opportunity"]["version"] == 2  # no-op
    r = client.patch(url, headers=charity[1], json={"expected_version": 2, "title": "Packing day for 300 families"})
    assert len(_notes("OPPORTUNITY_CHANGED")) == 2  # a title change notifies nobody
    with new_session() as s:
        edits = s.execute(select(OpportunityEdit).order_by(OpportunityEdit.created_at)).scalars().all()
        assert [(e.old_values, e.new_values) for e in edits] == [
            ({"volunteers_needed": 10, "start_time": "09:00:00"}, {"volunteers_needed": 6, "start_time": "10:00:00"}),
            ({"title": "Food parcel packing day"}, {"title": "Packing day for 300 families"})]
    today = publish(client, charity[1], date="2026-11-21", start_time="15:00", end_time="17:00")
    on_the_date = client.patch(f"/api/v1/opportunities/{today['id']}", headers=charity[1], json={"expected_version": 1, "title": "Changed today"})
    assert (on_the_date.status_code, code(on_the_date)) == (409, "INVALID_STATUS")


def test_fr_usvr_09_cancel_with_a_reason_cancels_and_notifies_all_applications(client, charity, school, independent):
    o = publish(client, charity[1])
    a = apply(client, school[1], o["id"], 6).json()["application"]
    decide(client, charity[1], a["id"])
    apply(client, independent[1], o["id"], 5)
    url = f"/api/v1/opportunities/{o['id']}/cancel"
    assert _field(client.post(url, headers=charity[1], json={"reason": " "}))["code"] == "REASON_REQUIRED"
    r = client.post(url, headers=charity[1], json={"reason": "The venue is unavailable."})
    assert (r.json()["opportunity"]["status"], r.json()["opportunity"]["cancel_reason"]) == ("CANCELLED", "The venue is unavailable.")
    assert {x["status"] for x in client.get(f"/api/v1/opportunities/{o['id']}/applications", headers=charity[1]).json()["items"]} == {"CANCELLED"}
    assert {n.recipient_id for n in _notes("OPPORTUNITY_CANCELLED")} == {school[0].id, independent[0].id}
    assert client.post(url, headers=charity[1], json={"reason": "Again."}).json()["error"]["current_status"] == "CANCELLED"


def test_fr_usvr_10_after_the_end_attendance_for_every_accepted_application_then_completed(client, charity, school, independent, fixed_clock):
    o = publish(client, charity[1], volunteers_needed=20, date="2026-11-22")
    a = apply(client, school[1], o["id"], 12).json()["application"]
    decide(client, charity[1], a["id"])
    pending = apply(client, independent[1], o["id"], 6).json()["application"]
    url = f"/api/v1/opportunities/{o['id']}/complete"
    early = client.post(url, headers=charity[1], json={"attendance": [{"application_id": a["id"], "attended_count": 10}]})
    assert (early.status_code, code(early)) == (409, "INVALID_STATUS")
    fixed_clock.set(datetime(2026, 11, 22, 11, 0, tzinfo=UTC))  # 14:00 in Amman, after 13:00
    from tests.conftest import login

    h = login(client, charity[0])
    assert _field(client.post(url, headers=h, json={"attendance": []}))["field"] == "attendance"
    assert _field(client.post(url, headers=h, json={"attendance": [{"application_id": pending["id"], "attended_count": 1}]}))["field"] == "attendance"
    too_many = client.post(url, headers=h, json={"attendance": [{"application_id": a["id"], "attended_count": 13}]})
    assert _field(too_many)["field"] == "attendance[0].attended_count"
    done = client.post(url, headers=h, json={"attendance": [{"application_id": a["id"], "attended_count": 11}]})
    assert (done.status_code, done.json()["opportunity"]["status"]) == (200, "COMPLETED")
    items = {x["id"]: x for x in client.get(f"/api/v1/opportunities/{o['id']}/applications", headers=h).json()["items"]}
    assert (items[a["id"]]["attended_count"], items[pending["id"]]["status"]) == (11, "CLOSED")
    with new_session() as s:
        assert s.execute(select(ApplicationStatusLog.event).where(ApplicationStatusLog.to_status == "CLOSED")).scalars().all() == ["OPPORTUNITY_COMPLETED"]


# ---- visibility and history (FR-USVR-11/12) -----------------------------------------------------------------------------


def test_fr_usvr_11_12_each_side_sees_only_its_own_and_administrators_see_all(client, charity, charity2, school, independent, admin, fixed_clock):
    o = publish(client, charity[1], date="2026-11-22")
    a = apply(client, school[1], o["id"], 5).json()["application"]
    assert _opp(client, charity2[1], o["id"]).status_code == 404
    assert client.get(f"/api/v1/opportunities/{o['id']}/applications", headers=charity2[1]).status_code == 404
    assert client.get(f"/api/v1/opportunities/{o['id']}/applications", headers=school[1]).status_code == 403
    assert client.post(f"/api/v1/applications/{a['id']}/withdraw", headers=independent[1]).status_code == 404
    assert [x["id"] for x in client.get("/api/v1/opportunities/mine", headers=charity[1]).json()["items"]] == [o["id"]]
    assert client.get("/api/v1/opportunities/mine", headers=charity2[1]).json()["total"] == 0
    assert [x["id"] for x in client.get("/api/v1/applications/mine", headers=school[1]).json()["items"]] == [a["id"]]
    assert client.get("/api/v1/applications/mine", headers=independent[1]).json()["total"] == 0
    assert client.get("/api/v1/admin/opportunities", headers=admin[1], params={"charity_id": str(charity[0].id)}).json()["total"] == 1
    assert client.get(f"/api/v1/opportunities/{o['id']}/applications", headers=admin[1]).json()["total"] == 1
    assert client.get("/api/v1/admin/opportunities", headers=charity[1]).status_code == 403
    fixed_clock.set(datetime(2026, 11, 22, 8, tzinfo=UTC))  # 11:00 in Amman: started
    from tests.conftest import login

    assert _opp(client, login(client, school[0]), o["id"]).status_code == 200  # applied: still visible
    assert _opp(client, login(client, independent[0]), o["id"]).status_code == 404  # did not apply: gone from browse and detail
    tick()
