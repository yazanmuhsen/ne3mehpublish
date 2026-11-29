"""Module 2.6: FR-DCC-01…06, AC-DCC-01/02/03, D-19…D-22, GR-16."""

from __future__ import annotations

import uuid

from sqlalchemy import select, text

from app.core.audit import AdminActionLog
from app.core.db import new_session, unit_of_work
from app.modules.dcc.models import ArrangementLog, HandoffContact, Message, Report, ReportStatusLog
from tests.aidm.conftest import offer, propose, request  # noqa: F401
from tests.cnm.conftest import tick
from tests.dcc.conftest import code, crid, d, notes, proposal


def _post(client, h, did, body="Hello"):  # noqa: ANN001, ANN201
    return client.post(f"/api/v1/donations/{did}/messages", headers=h, json={"client_request_id": crid(), "body": body})


def _arr(client, h, did):  # noqa: ANN001, ANN201
    return client.get(f"/api/v1/donations/{did}", headers=h).json()["donation"]["arrangement"]


def _propose(client, h, did, **over):  # noqa: ANN001, ANN003, ANN201
    tick()
    return client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=h, json=proposal(**over))


# ---- the donation page (D-19, FR-DCC-03) ------------------------------------------------------------------------


def test_d_19_a_proposal_is_not_a_donation_a_confirmed_match_is(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity)
    assert client.get(f"/api/v1/donations/{m.id}", headers=donor[1]).status_code == 404  # AC-DCC-01: no conversation before CONFIRMED
    assert client.get(f"/api/v1/donations/{m.id}/messages", headers=donor[1]).status_code == 404


def test_fr_dcc_03_page_shows_locations_prefill_and_both_contacts_prefilled_from_profiles(client, donor, charity, donation):
    body = client.get(f"/api/v1/donations/{donation['id']}", headers=donor[1]).json()["donation"]
    assert (body["view"], body["my_side"], body["offer_status"], body["match_status"]) == ("ACTIVE", "DONOR", "MATCHED", "CONFIRMED")
    assert body["pickup_location"]["address_text"] == "12 Rainbow St, Amman"
    assert body["request_location"]["address_text"] == "University St 45, Amman"
    assert {c["side"]: c["name"] for c in body["handoff_contacts"]} == {"DONOR": "Test Contact", "RECEIVER": "Test Contact"}
    assert body["arrangement"] is None and body["conversation"] == {"can_read": True, "can_post": True}
    assert body["arrangement_prefill"] == {"date": d(1), "start_time": "10:00",
                                           "locations": {"CHARITY_COLLECTS": "12 Rainbow St, Amman", "DONOR_DELIVERS": "University St 45, Amman", "OTHER": ""}}
    assert set(body["allowed_actions"]) == {"PROPOSE_ARRANGEMENT", "EDIT_CONTACT", "REPORT_PROBLEM", "CANCEL_OFFER"}
    assert body["timeline"][0]["event"] == "CONFIRMED"


def test_fr_dcc_01_list_active_donations_newest_first(client, donor, charity, donation):
    items = client.get("/api/v1/donations", headers=charity[1]).json()["items"]
    assert [i["id"] for i in items] == [donation["id"]] and items[0]["counterparty"]["name"] == "Jasmine Restaurant"
    assert client.get("/api/v1/donations?view=COMPLETED", headers=charity[1]).json()["total"] == 0


def test_gr_02_others_get_not_found(client, donation, charity2):
    assert client.get(f"/api/v1/donations/{donation['id']}", headers=charity2[1]).status_code == 404
    assert _post(client, charity2[1], donation["id"]).status_code == 404


# ---- conversation (FR-DCC-01/05, AC-DCC-01/02) -------------------------------------------------------------------


def test_fr_dcc_01_both_parties_post_the_other_side_is_notified_messages_oldest_first(client, donor, charity, donation):
    did = donation["id"]
    r1 = _post(client, charity[1], did, "  When can we come?  ")
    assert r1.status_code == 201 and r1.json()["message"]["body"] == "When can we come?"
    tick()
    _post(client, donor[1], did, "Tomorrow at 10:30")
    items = client.get(f"/api/v1/donations/{did}/messages", headers=donor[1]).json()["items"]
    assert [(i["body"], i["mine"], i["sender_name"]) for i in items] == [
        ("When can we come?", False, "Al-Khair Charity"), ("Tomorrow at 10:30", True, "Jasmine Restaurant")]
    assert [n.recipient_id for n in notes("NEW_MESSAGE")] == [donor[0].id, charity[0].id]


def test_gr_08_a_repeated_message_returns_the_stored_one(client, donor, donation):
    body = {"client_request_id": crid(), "body": "Once"}
    url = f"/api/v1/donations/{donation['id']}/messages"
    first, again = client.post(url, headers=donor[1], json=body), client.post(url, headers=donor[1], json=body)
    assert (first.status_code, again.status_code) == (201, 200) and first.json()["message"]["id"] == again.json()["message"]["id"]


def test_fr_dcc_01_plain_text_1_to_1000(client, donor, donation):
    assert _post(client, donor[1], donation["id"], "   ").json()["error"]["fields"] == [{"field": "body", "code": "FIELD_REQUIRED"}]
    assert _post(client, donor[1], donation["id"], "x" * 1001).json()["error"]["fields"] == [{"field": "body", "code": "LENGTH_INVALID"}]


def test_ac_dcc_01_after_completed_posting_is_refused_reading_stays(client, donor, charity, donation):
    from app.core.audit import ActorType
    from app.modules.aidm import internal as I
    from app.modules.dcm import transitions as T

    _post(client, donor[1], donation["id"], "See you")
    with unit_of_work() as uow:  # what 2.7's confirmations do: T8 → T11 → P5
        oid = uuid.UUID(donation["offer"]["id"])
        T.mark_collected(uow.session, oid, donor[0].id)
        T.mark_completed(uow.session, oid, ActorType.ORGANIZATION, charity[0].id)
        I.complete_confirmed_match(uow.session, oid, ActorType.ORGANIZATION, charity[0].id)
    r = _post(client, charity[1], donation["id"])
    assert (r.status_code, code(r), r.json()["error"]["current_status"]) == (409, "INVALID_STATUS", "COMPLETED")
    assert client.get(f"/api/v1/donations/{donation['id']}/messages", headers=charity[1]).json()["total"] == 1
    body = client.get(f"/api/v1/donations/{donation['id']}", headers=charity[1]).json()["donation"]
    assert body["view"] == "COMPLETED" and body["conversation"] == {"can_read": True, "can_post": False}


def test_ac_dcc_01_posting_allowed_while_collected(client, donor, charity, donation):
    from app.modules.dcm import transitions as T

    with unit_of_work() as uow:
        T.mark_collected(uow.session, uuid.UUID(donation["offer"]["id"]), donor[0].id)
    assert _post(client, charity[1], donation["id"]).status_code == 201


def test_ac_dcc_02_admin_refused_until_a_report_then_posts_as_administrator(client, donor, charity, admin, donation):
    did = donation["id"]
    assert client.get(f"/api/v1/donations/{did}", headers=admin[1]).status_code == 200  # the page, not the conversation
    r = client.get(f"/api/v1/donations/{did}/messages", headers=admin[1])
    assert (r.status_code, code(r)) == (403, "FORBIDDEN")
    assert _post(client, admin[1], did).status_code == 403
    client.post(f"/api/v1/donations/{did}/reports", headers=charity[1],
                json={"client_request_id": crid(), "problem_type": "NO_SHOW", "description": "Nobody answered the phone."})
    assert client.get(f"/api/v1/donations/{did}/messages", headers=admin[1]).status_code == 200
    posted = _post(client, admin[1], did, "We are checking.")
    assert posted.status_code == 201 and posted.json()["message"]["sender_name"] == "Administrator"
    assert posted.json()["message"]["sender_type"] == "ADMIN"
    seen = client.get(f"/api/v1/donations/{did}/messages", headers=donor[1]).json()["items"][-1]
    assert (seen["sender_name"], seen["mine"]) == ("Administrator", False)
    with new_session() as s:
        assert s.execute(select(AdminActionLog.action)).scalars().all() == ["DONATION_MESSAGE"]
    assert {n.recipient_id for n in notes("NEW_MESSAGE")} == {donor[0].id, charity[0].id}


def test_ac_dcc_02_admin_reads_while_under_review(client, donor, admin, donation):
    from app.core.audit import ActorType
    from app.modules.dcm import transitions as T

    with unit_of_work() as uow:
        T.mark_under_review(uow.session, uuid.UUID(donation["offer"]["id"]), ActorType.SYSTEM, None)
    assert client.get(f"/api/v1/donations/{donation['id']}/messages", headers=admin[1]).status_code == 200


def test_fr_dcc_05_messages_cannot_be_edited_or_deleted(client, donor, donation):
    _post(client, donor[1], donation["id"])
    import pytest
    from sqlalchemy.exc import DBAPIError

    for sql in ("UPDATE message SET body = 'changed'", "DELETE FROM message"):
        with pytest.raises(DBAPIError, match="append-only"), unit_of_work() as uow:
            uow.session.execute(text(sql))
    with new_session() as s:
        assert s.execute(select(Message.body)).scalars().all() == ["Hello"]


# ---- arrangement (FR-DCC-02/03/04, AC-DCC-03) ---------------------------------------------------------------------


def test_fr_dcc_02_propose_counter_accept(client, donor, charity, donation):
    did = donation["id"]
    r = _propose(client, charity[1], did)
    assert r.status_code == 200
    a = r.json()["arrangement"]
    assert (a["status"], a["version"], a["proposed_by_side"], a["can_accept"]) == ("PROPOSED", 1, "RECEIVER", False)
    assert [n.recipient_id for n in notes("ARRANGEMENT_PROPOSED")] == [donor[0].id]
    assert _arr(client, donor[1], did)["can_accept"] is True
    own = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    assert (own.status_code, code(own)) == (409, "INVALID_STATUS")  # nobody accepts their own
    counter = _propose(client, donor[1], did, transport_method="DONOR_DELIVERS", location_text="University St 45, Amman",
                       start_time="11:00", expected_version=1)
    assert counter.json()["arrangement"]["proposed_by_side"] == "DONOR" and counter.json()["arrangement"]["version"] == 2
    stale = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    assert (code(stale), stale.json()["error"]["current_version"]) == ("ARRANGEMENT_CHANGED", 2)
    tick()
    ok = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 2})
    a = ok.json()["arrangement"]
    assert a["status"] == "AGREED" and a["agreed"]["transport_method"] == "DONOR_DELIVERS" and a["agreed"]["start_time"] == "11:00"
    assert [n.recipient_id for n in notes("ARRANGEMENT_AGREED")] == [donor[0].id]
    with new_session() as s:
        assert [x.event for x in s.execute(select(ArrangementLog).order_by(ArrangementLog.created_at)).scalars()] == ["PROPOSED", "PROPOSED", "AGREED"]


def test_fr_dcc_02_first_proposal_needs_no_version_later_ones_do(client, donor, charity, donation):
    did = donation["id"]
    _propose(client, donor[1], did)
    r = _propose(client, charity[1], did)  # no expected_version once a row exists
    assert (code(r), r.json()["error"]["current_version"]) == ("ARRANGEMENT_CHANGED", 1)


def test_fr_dcc_02_not_in_the_past_and_food_not_after_expiry_and_free_of_windows(client, donor, donation):
    did = donation["id"]
    past = _propose(client, donor[1], did, date=d(0), start_time="11:59")  # now is 12:00 Amman
    assert past.json()["error"]["fields"] == [{"field": "date", "code": "START_IN_PAST"}]
    late = _propose(client, donor[1], did, date=d(31))  # rice expires at d(30)
    assert late.json()["error"]["fields"] == [{"field": "date", "code": "VALUE_OUT_OF_RANGE"}]
    assert _propose(client, donor[1], did, date=d(30), start_time="20:00").status_code == 200  # outside every window: fine (D-21)


def test_fr_dcc_02_field_checks(client, donor, donation):
    did = donation["id"]
    r = _propose(client, donor[1], did, location_text="  ", notes="x" * 501, start_time="25:00")
    assert r.json()["error"]["fields"] == [{"field": "start_time", "code": "INVALID_FORMAT"}]
    r = _propose(client, donor[1], did, location_text="  ", notes="x" * 501)
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("location_text", "FIELD_REQUIRED"), ("notes", "LENGTH_INVALID")}
    r = _propose(client, donor[1], did, transport_method="BIKE")
    assert r.status_code == 400


def test_fr_dcc_03_accept_requires_the_acceptors_handoff_contact(client, donor, charity, donation):
    did = donation["id"]
    with unit_of_work() as uow:
        uow.session.execute(text("DELETE FROM handoff_contact WHERE side = 'RECEIVER'"))
    _propose(client, donor[1], did)
    r = client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    assert (r.status_code, code(r)) == (409, "HANDOFF_CONTACT_REQUIRED")
    c = client.put(f"/api/v1/donations/{did}/handoff-contact", headers=charity[1], json={"name": "Driver Sami", "phone": "+962 79 000-1111"})
    assert c.status_code == 200 and c.json()["contact"] == {**c.json()["contact"], "side": "RECEIVER", "phone": "+962790001111"}
    assert client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1}).status_code == 200
    contacts = client.get(f"/api/v1/donations/{did}", headers=donor[1]).json()["donation"]["handoff_contacts"]
    assert {c["side"]: c["name"] for c in contacts}["RECEIVER"] == "Driver Sami"


def test_fr_dcc_03_contact_checks_and_log(client, charity, donation):
    did = donation["id"]
    r = client.put(f"/api/v1/donations/{did}/handoff-contact", headers=charity[1], json={"name": "A", "phone": "12"})
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("name", "LENGTH_INVALID"), ("phone", "PHONE_INVALID")}
    client.put(f"/api/v1/donations/{did}/handoff-contact", headers=charity[1], json={"name": "Huda Kamal", "phone": "0781112233"})
    with new_session() as s:
        log = s.execute(select(ArrangementLog).where(ArrangementLog.event == "CONTACT_SET")).scalar_one()
        assert (log.side, log.old_values["name"], log.new_values) == ("RECEIVER", "Test Contact", {"name": "Huda Kamal", "phone": "0781112233"})
        assert s.get(HandoffContact, (uuid.UUID(did), "RECEIVER")).phone == "0781112233"


def test_fr_dcc_02_reject_with_reason_keeps_nothing_agreed(client, donor, charity, donation):
    did = donation["id"]
    _propose(client, donor[1], did)
    r = client.post(f"/api/v1/donations/{did}/arrangement/reject", headers=charity[1], json={"expected_version": 1, "reason": "Too early"})
    assert r.json()["arrangement"]["status"] == "REJECTED" and r.json()["arrangement"]["agreed"] is None
    [n] = notes("ARRANGEMENT_REJECTED")
    assert (n.recipient_id, n.params["reason"]) == (donor[0].id, "Too early")
    assert _propose(client, charity[1], did, expected_version=2).status_code == 200  # either side proposes again


def test_ac_dcc_03_changing_an_agreed_arrangement_goes_back_to_proposed_with_old_and_new_values(client, donor, charity, donation):
    did = donation["id"]
    _propose(client, donor[1], did)
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    r = _propose(client, charity[1], did, start_time="12:30", expected_version=2)
    a = r.json()["arrangement"]
    assert a["status"] == "PROPOSED" and a["agreed"]["start_time"] == "10:30" and a["proposal"]["start_time"] == "12:30"
    [n] = notes("ARRANGEMENT_CHANGED")
    assert n.recipient_id == donor[0].id
    assert (n.params["previous"]["start_time"], n.params["new"]["start_time"]) == ("10:30", "12:30")
    with new_session() as s:
        log = s.execute(select(ArrangementLog).where(ArrangementLog.event == "CHANGED")).scalar_one()
        assert (log.old_values["start_time"], log.new_values["start_time"]) == ("10:30", "12:30")


def test_fr_dcc_04_changes_only_while_the_offer_is_matched(client, donor, charity, donation):
    from app.modules.dcm import transitions as T

    did = donation["id"]
    with unit_of_work() as uow:
        T.mark_collected(uow.session, uuid.UUID(donation["offer"]["id"]), donor[0].id)
    r = _propose(client, charity[1], did)
    assert (r.status_code, code(r), r.json()["error"]["current_status"]) == (409, "INVALID_STATUS", "COLLECTED")
    assert client.put(f"/api/v1/donations/{did}/handoff-contact", headers=charity[1],
                      json={"name": "Still editable", "phone": "0781112233"}).status_code == 200  # active donation


def test_gr_02_administrators_cannot_arrange_or_report(client, admin, donation):
    did = donation["id"]
    assert _propose(client, admin[1], did).status_code == 403
    assert client.post(f"/api/v1/donations/{did}/reports", headers=admin[1],
                       json={"client_request_id": crid(), "problem_type": "OTHER", "description": "Admin cannot report"}).status_code == 403


# ---- problem report (FR-DCC-06) --------------------------------------------------------------------------------------


def test_fr_dcc_06_report_creates_a_donation_report_once_status_unchanged(client, donor, charity, donation):
    did = donation["id"]
    body = {"client_request_id": crid(), "problem_type": "ITEM_MISMATCH", "description": "  The rice was lentils.  "}
    r = client.post(f"/api/v1/donations/{did}/reports", headers=charity[1], json=body)
    assert r.status_code == 201 and r.json()["report"]["status"] == "OPEN"
    assert client.post(f"/api/v1/donations/{did}/reports", headers=charity[1], json=body).status_code == 200  # repeat
    again = client.post(f"/api/v1/donations/{did}/reports", headers=charity[1],
                        json={**body, "client_request_id": crid()})
    assert (again.status_code, code(again)) == (409, "ALREADY_EXISTS")
    assert client.post(f"/api/v1/donations/{did}/reports", headers=donor[1], json={**body, "client_request_id": crid()}).status_code == 201
    with new_session() as s:
        reports = s.execute(select(Report).order_by(Report.created_at)).scalars().all()
        assert [(x.type, x.problem_type, x.description) for x in reports][0] == ("DONATION", "ITEM_MISMATCH", "The rice was lentils.")
        assert len(s.execute(select(ReportStatusLog)).scalars().all()) == 2
    assert [n.recipient_id for n in notes("REPORT_RECEIVED")] == [charity[0].id, donor[0].id]
    page = client.get(f"/api/v1/donations/{did}", headers=charity[1]).json()["donation"]
    assert page["offer_status"] == "MATCHED" and page["my_open_report"]["status"] == "OPEN" and "REPORT_PROBLEM" not in page["allowed_actions"]


def test_fr_dcc_06_description_10_to_1000_and_known_types(client, charity, donation):
    url = f"/api/v1/donations/{donation['id']}/reports"
    r = client.post(url, headers=charity[1], json={"client_request_id": crid(), "problem_type": "NO_SHOW", "description": "short"})
    assert r.json()["error"]["fields"] == [{"field": "description", "code": "LENGTH_INVALID"}]
    r = client.post(url, headers=charity[1], json={"client_request_id": crid(), "problem_type": "LATE", "description": "Long enough text"})
    assert r.status_code == 400


def test_c1_contacts_are_created_in_the_confirmation_transaction(client, donation):
    with new_session() as s:
        rows = s.execute(select(HandoffContact).where(HandoffContact.match_id == uuid.UUID(donation["id"]))).scalars().all()
        assert sorted((c.side, c.phone) for c in rows) == [("DONOR", "+962791234567"), ("RECEIVER", "+962791234567")]
