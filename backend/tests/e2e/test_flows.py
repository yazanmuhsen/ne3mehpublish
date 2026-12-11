"""P16 STEP 2 — end-to-end flows a) … h) at the API level: real database, real worker code, controlled clock.

Each test walks one flow across modules exactly as the app does (HTTP only), lets the worker run between
steps, and checks what every party sees afterwards.
"""

from __future__ import annotations

import uuid
from datetime import UTC, datetime

from sqlalchemy import select

from app.core.audit import AdminActionLog
from app.core.auth.models import AccountStatusLog
from app.core.auth.models import Category as OrgCategory
from app.core.db import new_session
from app.modules.aidm.models import MatchStatusLog
from app.modules.dcm.models import OfferStatusLog
from app.modules.na.models import EmailOutbox
from tests.cnm.conftest import tick
from tests.conftest import login
from tests.e2e.conftest import (
    accept,
    agree,
    confirmed_donation,
    d,
    events,
    org,
    post_offer,
    post_request,
    proposals,
    run_periodic,
    work,
)
from tests.ovam.conftest import PASSWORD, bearer, business_form, register

API = "/api/v1"


def code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def emails(account_id) -> list[str]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(EmailOutbox.event_code).where(EmailOutbox.account_id == uuid.UUID(str(account_id)))
                              .order_by(EmailOutbox.created_at)).scalars())


# a) register → approve → login (2.1, 2.8) ------------------------------------------------------------------------------


def test_e2e_a_register_approve_login(client, admin):
    form = business_form(name="Al-Amal Restaurant", preferred_language="AR")
    r = register(client, form)
    assert r.status_code == 201 and r.json()["account"]["status"] == "PENDING"
    account_id = r.json()["account"]["id"]
    pending_session = bearer(r)
    # Pending: logged in, but only the status screen works (GR-01).
    assert client.get(f"{API}/me", headers=pending_session).json()["account"]["status"] == "PENDING"
    refused = client.get(f"{API}/offers/mine", headers=pending_session)
    assert refused.status_code == 403 and code(refused) == "ACCOUNT_NOT_APPROVED"

    # The administrator finds it in the pending list (oldest first), reads the document and approves.
    listed = client.get(f"{API}/admin/accounts", headers=admin[1], params={"status": "PENDING"}).json()["items"]
    assert [a["id"] for a in listed] == [account_id]
    assert client.get(f"{API}/admin/accounts/{account_id}/document", headers=admin[1]).status_code == 200
    tick()
    approved = client.post(f"{API}/admin/accounts/{account_id}/approve", headers=admin[1], json={})
    assert approved.status_code == 200 and approved.json()["account"]["status"] == "APPROVED"
    work()

    # 2.8: email + in-app (+ push) for the approval, after commit; both logs written (GR-10).
    assert "ACCOUNT_APPROVED" in emails(account_id) and events(uuid.UUID(account_id)) == ["ACCOUNT_APPROVED"]
    with new_session() as s:
        log = s.execute(select(AccountStatusLog).where(AccountStatusLog.account_id == uuid.UUID(account_id))
                        .order_by(AccountStatusLog.created_at.desc())).scalars().first()
        assert (log.from_status, log.to_status, log.actor_type, log.actor_id) == ("PENDING", "APPROVED", "ADMIN", admin[0].id)
        assert s.execute(select(AdminActionLog).where(AdminActionLog.admin_id == admin[0].id)).scalars().first() is not None

    # The organization logs in and works as an Approved Donator; the notification center shows the approval.
    session = client.post(f"{API}/auth/login", json={"email": form["email"], "password": PASSWORD})
    assert session.status_code == 200 and session.json()["account"]["status"] == "APPROVED"
    h = bearer(session)
    assert client.get(f"{API}/offers/mine", headers=h).status_code == 200
    center = client.get(f"{API}/notifications", headers=h).json()
    assert center["unread_count"] == 1 and center["items"][0]["event_code"] == "ACCOUNT_APPROVED"


# b) offer + request → matching → both accept → CONFIRMED (2.2, 2.4, 2.5) -----------------------------------------------


def test_e2e_b_offer_request_matching_both_accept_confirmed(client, donor, charity, charity2, demo_ai):
    o = post_offer(client, donor[1])
    r = post_request(client, charity[1])
    r2 = post_request(client, charity2[1], quantity="15")  # a competitor for the same offer
    work()  # the matching runs queued in those transactions (GR-07)

    mine = proposals(client, charity[1])
    assert len(mine) == 1 and mine[0]["status"] == "PENDING" and mine[0]["needs_my_response"] is True
    mid = mine[0]["id"]
    [other] = proposals(client, charity2[1])
    assert len(proposals(client, donor[1])) == 2
    assert "MATCH_PROPOSED" in events(donor[0].id) and "MATCH_PROPOSED" in events(charity[0].id)

    detail = client.get(f"{API}/matches/{mid}", headers=charity[1]).json()["match"]
    assert detail["suitability_source"] == "AI" and detail["components"]["suitability"] == 1.0 and detail["score"] >= 50
    assert detail["counterparty"]["name"] == "Jasmine Restaurant" and detail["counterparty_location"] is None  # hidden until confirmed

    first = accept(client, charity[1], mid)
    assert first.status_code == 200 and first.json()["confirmed"] is False
    assert client.get(f"{API}/offers/{o['id']}", headers=donor[1]).json()["offer"]["status"] == "AVAILABLE"  # nothing reserved
    second = accept(client, donor[1], mid)
    body = second.json()
    assert second.status_code == 200 and body["confirmed"] is True
    assert (body["counted_quantity"], body["remaining_quantity"], body["request_status"], body["cancelled_competing_count"]) == (
        "20.00", "0.00", "MATCHED", 1)
    work()

    assert client.get(f"{API}/offers/{o['id']}", headers=donor[1]).json()["offer"]["status"] == "MATCHED"
    req = client.get(f"{API}/requests/{r['id']}", headers=charity[1]).json()["request"]
    assert (req["status"], req["matched_quantity"], req["remaining_quantity"]) == ("MATCHED", "20.00", "0.00")
    lost = client.get(f"{API}/matches/{other['id']}", headers=charity2[1]).json()["match"]
    assert (lost["status"], lost["cancel_reason"]) == ("CANCELLED", "COMPETING_OFFER_MATCHED")
    assert client.get(f"{API}/requests/{r2['id']}", headers=charity2[1]).json()["request"]["remaining_quantity"] == "15.00"
    # After confirmation each side sees the other's address (PFR-DCM-02, FR-CNM-06).
    seen = client.get(f"{API}/matches/{mid}", headers=charity[1]).json()["match"]
    assert seen["status"] == "CONFIRMED" and seen["counterparty_location"] is not None
    assert "MATCH_CONFIRMED" in events(donor[0].id) and "MATCH_CONFIRMED" in events(charity[0].id)
    assert "MATCH_CANCELLED_COMPETING" in events(charity2[0].id)
    with new_session() as s:
        trail = s.execute(select(MatchStatusLog.to_status).where(MatchStatusLog.match_id == uuid.UUID(mid))
                          .order_by(MatchStatusLog.created_at, MatchStatusLog.id)).scalars().all()
        assert trail[0] == "PENDING" and trail[-1] == "CONFIRMED"
        assert s.execute(select(OfferStatusLog.to_status).where(OfferStatusLog.offer_id == uuid.UUID(o["id"]))
                         .order_by(OfferStatusLog.created_at.desc())).scalars().first() == "MATCHED"


# c) description → Drafts → confirm → matched (2.3, 2.5) ----------------------------------------------------------------


def test_e2e_c_description_drafts_confirm_matched(client, donor, charity, demo_ai):
    r = post_request(client, charity[1], item_name="rice", quantity="20")
    work()
    sub = client.post(f"{API}/ai-extractions", headers=donor[1],
                      json={"client_request_id": str(uuid.uuid4()), "description": "20 kg rice and 3 boxes of milk expiring 2026-12-01"})
    assert sub.status_code == 202 and sub.json()["extraction"]["status"] == "PROCESSING"
    eid = sub.json()["extraction"]["id"]
    work()  # the extraction runs after commit

    detail = client.get(f"{API}/ai-extractions/{eid}", headers=donor[1]).json()
    assert detail["extraction"]["status"] == "COMPLETED" and len(detail["drafts"]) == 2
    assert "DRAFTS_READY" in events(donor[0].id)
    rice, milk = (client.get(f"{API}/drafts/{x['id']}", headers=donor[1]).json()["draft"] for x in detail["drafts"])
    assert (rice["item_name"], rice["quantity"], rice["unit"]) == ("rice", "20.00", "KG")
    assert (milk["item_name"], milk["quantity"], milk["unit"], milk["expiry_date"]) == ("milk", "3.00", "BOXES", "2026-12-01")
    # Drafts are not offers yet: not in "my offers", not matched.
    assert client.get(f"{API}/offers/mine", headers=donor[1]).json()["items"] == []
    assert proposals(client, charity[1]) == []

    tick()
    done = client.post(f"{API}/drafts/{rice['id']}/confirm", headers=donor[1], json={
        "expected_version": rice["version"], "expiry_date": d(30), "availability_start": d(0), "availability_end": d(3),
        "pickup_address_text": "12 Rainbow St, Amman", "pickup_latitude": 31.95, "pickup_longitude": 35.92,
        "handling": {"refrigerated": None, "sealed_packaging": True, "fits_passenger_car": True},
        "collection_windows": [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}]})
    assert done.status_code == 200, done.text
    offer = done.json()["offer"]
    assert (offer["id"], offer["status"], offer["origin"]) == (rice["id"], "AVAILABLE", "AI")  # same id (T3)
    work()  # TR2: matching for the new offer

    [p] = proposals(client, charity[1])
    assert p["offer"]["id"] == rice["id"] and p["request"]["id"] == r["id"] and p["status"] == "PENDING"
    assert accept(client, charity[1], p["id"]).status_code == 200
    assert accept(client, donor[1], p["id"]).json()["confirmed"] is True
    assert client.get(f"{API}/offers/{rice['id']}", headers=donor[1]).json()["offer"]["status"] == "MATCHED"
    # The other Draft is still a Draft.
    assert [x["id"] for x in client.get(f"{API}/drafts", headers=donor[1]).json()["items"]] == [milk["id"]]


# d) chat → Agreed → Handed over → Received → Completed → history → impact → review (2.6, 2.7, 2.9, 2.10, 2.13) ---------


def test_e2e_d_chat_arrangement_handoff_history_impact_review(client, donor, charity, demo_ai):
    did, o, _r = confirmed_donation(client, donor, charity)
    base = f"{API}/donations/{did}"

    said = client.post(f"{base}/messages", headers=donor[1], json={"client_request_id": str(uuid.uuid4()), "body": "Hello, when can you come?"})
    assert said.status_code == 201, said.text
    tick()
    client.post(f"{base}/messages", headers=charity[1], json={"client_request_id": str(uuid.uuid4()), "body": "Tomorrow morning."})
    thread = client.get(f"{base}/messages", headers=charity[1]).json()["items"]
    assert len(thread) == 2
    work()
    assert "NEW_MESSAGE" in events(charity[0].id) and "NEW_MESSAGE" in events(donor[0].id)

    agree(client, donor, charity, did)
    page = client.get(base, headers=charity[1]).json()["donation"]
    assert page["arrangement"]["status"] == "AGREED" and page["pickup_location"] is not None
    work()
    assert "ARRANGEMENT_PROPOSED" in events(charity[0].id) and "ARRANGEMENT_AGREED" in events(donor[0].id)

    tick()
    handed = client.post(f"{base}/confirmations", headers=donor[1], json={"answer": "HANDED_OVER"})
    assert handed.status_code == 200 and handed.json()["donation"]["offer_status"] == "COLLECTED"
    tick()
    received = client.post(f"{base}/confirmations", headers=charity[1],
                           json={"answer": "RECEIVED", "received_quantity": "18", "note": "Two bags were torn."})
    assert received.status_code == 200 and received.json()["donation"]["offer_status"] == "COMPLETED"
    work()
    assert "DONATION_COMPLETED" in events(donor[0].id) and "DONATION_COMPLETED" in events(charity[0].id)
    # Read-only conversation afterwards (AC-DCC-01).
    late = client.post(f"{base}/messages", headers=donor[1], json={"client_request_id": str(uuid.uuid4()), "body": "Thanks"})
    assert late.status_code == 409

    # 2.9 history: in Completed for both, with the merged timeline.
    for h in (donor[1], charity[1]):
        items = client.get(f"{API}/donations", headers=h, params={"view": "COMPLETED"}).json()["items"]
        assert [i["id"] for i in items] == [did]
        assert client.get(f"{API}/donations", headers=h, params={"view": "ACTIVE"}).json()["items"] == []
    page = client.get(base, headers=donor[1]).json()["donation"]
    assert (page["offer_quantity"], page["counted_quantity"], page["received_quantity"]) == ("20.00", "20.00", "18.00")
    assert page["outcome"]["outcome"] == "COMPLETED"
    sources = {e["source"] for e in page["timeline"]}
    assert {"OFFER", "MATCH", "ARRANGEMENT", "CONFIRMATION"} <= sources

    # 2.10 impact: the received quantity counts (18 kg → 36 meals at 0.5 kg per meal).
    period = {"from": "2026-11-01", "to": "2026-11-30"}
    impact = client.get(f"{API}/impact/me", headers=donor[1], params=period).json()["impact"]
    assert (impact["donations_confirmed"], impact["donations_completed"]) == (1, 1)
    assert impact["verified_totals"] == [{"unit": "KG", "category": "PACKAGED_FOOD", "quantity": "18.00", "label": "VERIFIED"}]
    meals = next(e for e in impact["estimates"] if e["metric"] == "MEALS")
    assert (meals["value"], meals["label"]) == ("36.00", "ESTIMATED"), meals

    # 2.13 reviews: each side once; the rating reaches the public profile.
    tick()
    rv = client.post(f"{base}/reviews", headers=charity[1], json={
        "client_request_id": str(uuid.uuid4()), "overall_rating": 5, "quality_rating": 4, "condition_rating": 5, "freshness_rating": 4,
        "quantity_matched": False, "comment": "Well packed."})
    assert rv.status_code == 201, rv.text
    tick()
    rv2 = client.post(f"{base}/reviews", headers=donor[1], json={
        "client_request_id": str(uuid.uuid4()), "overall_rating": 4, "communication_rating": 5, "coordination_rating": 4,
        "punctuality_rating": 4, "comment": None})
    assert rv2.status_code == 201, rv2.text
    again = client.post(f"{base}/reviews", headers=donor[1], json={
        "client_request_id": str(uuid.uuid4()), "overall_rating": 1, "communication_rating": 1, "coordination_rating": 1,
        "punctuality_rating": 1, "comment": None})
    assert again.status_code == 409
    profile = client.get(f"{API}/organizations/{donor[0].id}", headers=charity[1]).json()["organization"]
    assert profile["rating"] == {"average": 5.0, "count": 1}
    assert client.get(f"{API}/organizations/{charity[0].id}", headers=donor[1]).json()["organization"]["rating"] == {"average": 4.0, "count": 1}


# e) Did not happen → Under Review → admin cancels → quantity released → re-matching (2.7, 2.4, 2.5, 2.11) --------------


def test_e2e_e_did_not_happen_under_review_admin_cancels_release_rematch(client, donor, donor2, charity, admin, demo_ai):
    did, o, r = confirmed_donation(client, donor, charity)
    # A second donor's offer arrives while the request is fully covered: no proposal.
    o2 = post_offer(client, donor2[1])
    work()
    assert proposals(client, donor2[1]) == []
    agree(client, donor, charity, did)
    base = f"{API}/donations/{did}"

    tick()
    no = client.post(f"{base}/confirmations", headers=charity[1], json={"answer": "DID_NOT_HAPPEN", "reason": "Nobody came at 10:30."})
    assert no.status_code == 200 and no.json()["donation"]["offer_status"] == "UNDER_REVIEW"
    work()
    for acc in (donor[0], charity[0], admin[0]):
        assert "DONATION_UNDER_REVIEW" in events(acc.id)

    # 2.11: the administrator home counts it; the Under Review case opens the conversation to administrators (GR-16).
    home = client.get(f"{API}/admin/dashboard", headers=admin[1]).json()
    assert str(did) in str(home)
    assert client.get(f"{base}/messages", headers=admin[1]).status_code == 200

    tick()
    cancelled = client.post(f"{API}/admin/donations/{did}/cancel", headers=admin[1], json={"reason": "Confirmed with both: no handoff."})
    assert cancelled.status_code == 200, cancelled.text
    page = client.get(base, headers=charity[1]).json()["donation"]
    assert (page["offer_status"], page["match_status"], page["outcome"]["outcome"]) == ("CANCELLED", "CANCELLED", "FAILED_COLLECTION")
    # The counted quantity is back on the request, once (I3).
    req = client.get(f"{API}/requests/{r['id']}", headers=charity[1]).json()["request"]
    assert (req["status"], req["matched_quantity"], req["remaining_quantity"]) == ("OPEN", "0.00", "20.00")
    with new_session() as s:
        actions = s.execute(select(AdminActionLog).where(AdminActionLog.admin_id == admin[0].id)).scalars().all()
        assert actions, "the administrator write is in the action log (GR-10)"

    work()  # TR6: matching re-runs for the request
    assert "DONATION_RESOLVED" in events(donor[0].id) and "DONATION_RESOLVED" in events(charity[0].id)
    [p] = proposals(client, donor2[1])
    assert p["offer"]["id"] == o2["id"] and p["request"]["id"] == r["id"] and p["status"] == "PENDING"
    assert client.get(f"{API}/donations", headers=donor[1], params={"view": "CANCELLED"}).json()["items"][0]["id"] == did


# f) suspend an account with open proposals and a confirmed donation (2.1, 2.5, 2.6) -------------------------------------


def test_e2e_f_suspend_account_with_open_proposals_and_confirmed_donation(client, donor, charity, charity2, admin, demo_ai):
    did, o, r = confirmed_donation(client, donor, charity)
    # A second offer of the same donor with an open proposal for another charity.
    o2 = post_offer(client, donor[1], item_name="Lentils")
    post_request(client, charity2[1], item_name="Lentils")
    work()
    [open_proposal] = proposals(client, charity2[1])
    assert open_proposal["status"] == "PENDING"
    browse = client.get(f"{API}/browse/offers", headers=charity2[1]).json()["items"]
    assert o2["id"] in [x["id"] for x in browse]

    tick()
    s = client.post(f"{API}/admin/accounts/{donor[0].id}/suspend", headers=admin[1], json={"reason": "Documents under re-check."})
    assert s.status_code == 200 and s.json()["account"]["status"] == "SUSPENDED"
    work()

    # Open proposals cancelled in the same transaction; the counterparty is told (AC-OVAM-37).
    gone = client.get(f"{API}/matches/{open_proposal['id']}", headers=charity2[1]).json()["match"]
    assert (gone["status"], gone["cancel_reason"]) == ("CANCELLED", "ACCOUNT_RESTRICTED")
    assert "COUNTERPARTY_UNAVAILABLE" in events(charity2[0].id)
    # The offer keeps its status but is hidden from browsing and matching.
    assert o2["id"] not in [x["id"] for x in client.get(f"{API}/browse/offers", headers=charity2[1]).json()["items"]]
    with new_session() as sn:
        from app.modules.dcm.models import Offer

        assert sn.get(Offer, uuid.UUID(o2["id"])).status == "AVAILABLE"
    # The live session ends on its next request (AC-OVAM-38); a new login is refused; only the account email was sent.
    kicked = client.get(f"{API}/offers/mine", headers=donor[1])
    assert kicked.status_code == 403 and code(kicked) == "ACCOUNT_SUSPENDED"
    relog = client.post(f"{API}/auth/login", json={"email": donor[0].email, "password": donor[0].password})
    assert relog.status_code == 403 and code(relog) == "ACCOUNT_SUSPENDED"
    assert "ACCOUNT_SUSPENDED" in emails(donor[0].id) and "ACCOUNT_SUSPENDED" not in events(donor[0].id)

    # The confirmed donation continues: the charity still sees it and can report the handoff problem.
    page = client.get(f"{API}/donations/{did}", headers=charity[1]).json()["donation"]
    assert (page["match_status"], page["offer_status"]) == ("CONFIRMED", "MATCHED")
    assert client.get(f"{API}/donations", headers=charity[1], params={"view": "ACTIVE"}).json()["items"][0]["id"] == did

    # Reactivation: the account works again and matching runs for its records (TR8).
    tick()
    back = client.post(f"{API}/admin/accounts/{donor[0].id}/reactivate", headers=admin[1], json={})
    assert back.status_code == 200 and back.json()["account"]["status"] == "APPROVED"
    work()
    h = login(client, donor[0])
    assert client.get(f"{API}/offers/mine", headers=h).status_code == 200
    assert o2["id"] in [x["id"] for x in client.get(f"{API}/browse/offers", headers=charity2[1]).json()["items"]]
    assert "ACCOUNT_REACTIVATED" in emails(donor[0].id)


# g) opportunity → applications → Filled → Completed (2.16) ---------------------------------------------------------------


def test_e2e_g_opportunity_applications_filled_completed(client, charity, admin, fixed_clock):
    school = org(client, OrgCategory.SCHOOL, "Amman Model School")
    group = org(client, OrgCategory.INDEPENDENT_VOLUNTEER, "Helping Hands")
    from tests.usvr.conftest import set_participants

    set_participants(group[0].id, 8)
    tick()
    pub = client.post(f"{API}/opportunities", headers=charity[1], json={
        "client_request_id": str(uuid.uuid4()), "title": "Food parcel packing day", "activity_description": "Packing 300 parcels.",
        "responsibilities": "Sorting, packing, loading.", "volunteers_needed": 20, "address_text": "45 University St, Amman",
        "latitude": 31.99, "longitude": 35.87, "date": d(1), "start_time": "09:00", "end_time": "13:00", "required_skills": None,
        "minimum_age": 14})
    assert pub.status_code == 201, pub.text
    opp = pub.json()["opportunity"]
    work()
    assert "OPPORTUNITY_PUBLISHED" in events(school[0].id) and "OPPORTUNITY_PUBLISHED" in events(group[0].id)
    assert [x["id"] for x in client.get(f"{API}/opportunities", headers=school[1]).json()["items"]] == [opp["id"]]

    def apply(h, count):  # noqa: ANN001, ANN202
        tick()
        r = client.post(f"{API}/opportunities/{opp['id']}/applications", headers=h, json={
            "client_request_id": str(uuid.uuid4()), "participant_count": count, "note": None, "contact_name": "Rana Haddad",
            "contact_phone": "+962776661234", "declaration_accepted": True})
        assert r.status_code == 201, r.text
        return r.json()["application"]

    a1, a2 = apply(school[1], 12), apply(group[1], 8)
    work()
    assert events(charity[0].id).count("APPLICATION_RECEIVED") == 2
    for a in (a1, a2):
        tick()
        ok = client.post(f"{API}/applications/{a['id']}/accept", headers=charity[1], json={})
        assert ok.status_code == 200, ok.text
    work()
    assert client.get(f"{API}/opportunities/{opp['id']}", headers=charity[1]).json()["opportunity"]["status"] == "FILLED"
    assert "APPLICATION_ACCEPTED" in events(school[0].id) and "APPLICATION_ACCEPTED" in events(group[0].id)
    # A Filled opportunity leaves the browse list.
    assert client.get(f"{API}/opportunities", headers=school[1]).json()["items"] == []

    # After the end time the charity records attendance and completes it.
    fixed_clock.set(datetime(2026, 11, 22, 11, 0, tzinfo=UTC))  # 14:00 in Amman, after 13:00
    h = login(client, charity[0])
    done = client.post(f"{API}/opportunities/{opp['id']}/complete", headers=h, json={"attendance": [
        {"application_id": a1["id"], "attended_count": 11}, {"application_id": a2["id"], "attended_count": 8}]})
    assert done.status_code == 200 and done.json()["opportunity"]["status"] == "COMPLETED", done.text
    mine = client.get(f"{API}/applications/mine", headers=login(client, school[0])).json()["items"]
    assert (mine[0]["status"], mine[0]["attended_count"]) == ("ACCEPTED", 11)
    assert client.get(f"{API}/admin/opportunities", headers=login(client, admin[0])).json()["items"][0]["status"] == "COMPLETED"


# h) AI unavailable: manual offer + FALLBACK proposals + template explanations (NFR-REL-05) -------------------------------


def test_e2e_h_ai_unavailable_manual_offer_fallback_proposals_template_explanations(client, donor, charity, no_ai, fixed_clock):
    # The description flow fails cleanly and keeps the text; the manual form always works (FR-AIDIE-06).
    sub = client.post(f"{API}/ai-extractions", headers=donor[1], json={"client_request_id": str(uuid.uuid4()), "description": "20 kg rice"})
    assert sub.status_code == 202
    work()
    got = client.get(f"{API}/ai-extractions/{sub.json()['extraction']['id']}", headers=donor[1]).json()
    ex = got["extraction"]
    assert (ex["status"], ex["failure_code"], got["description_text"]) == ("FAILED", "AI_UNAVAILABLE", "20 kg rice")
    assert "EXTRACTION_FAILED" in events(donor[0].id)

    o = post_offer(client, donor[1])  # manual
    r = post_request(client, charity[1])
    work()
    [p] = proposals(client, charity[1])
    m = client.get(f"{API}/matches/{p['id']}", headers=charity[1]).json()["match"]
    assert m["suitability_source"] == "FALLBACK" and m["components"]["suitability"] == 0.5 and m["score"] >= 50
    assert m["explanation"]["source"] == "TEMPLATE" and m["explanation"]["template_params"]

    # The whole donation still completes without the AI.
    assert accept(client, charity[1], p["id"]).status_code == 200
    assert accept(client, donor[1], p["id"]).json()["confirmed"] is True
    work()
    did = p["id"]
    agree(client, donor, charity, did)
    tick()
    assert client.post(f"{API}/donations/{did}/confirmations", headers=donor[1], json={"answer": "HANDED_OVER"}).status_code == 200
    tick()
    done = client.post(f"{API}/donations/{did}/confirmations", headers=charity[1], json={"answer": "RECEIVED", "received_quantity": "20"})
    assert done.json()["donation"]["offer_status"] == "COMPLETED"
    assert (o["id"], r["id"]) == (done.json()["donation"]["offer"]["id"], done.json()["donation"]["request"]["id"])
    # A pair below the minimum at S = 0.5 waits as a deferred pair and is retried when the AI is back (BR-AIDM-30):
    # the availability check runs every minute and never raises.
    fixed_clock.advance(minutes=6)
    run_periodic()
