"""Create (FR-CNM-01..03, 06, T1, GR-08) and read (PFR-CNM-01/02, GR-13)."""

from __future__ import annotations

import uuid

from sqlalchemy import select

from app.core.auth.models import AccountStatus, Category as OrgCategory, Role
from app.core.db import new_session
from app.modules.cnm.models import RequestStatusLog
from tests.cnm.conftest import code, create, d, fields, request_body
from tests.conftest import login, make_account, set_status


def test_fr_cnm_01_receiver_creates_an_open_request_logged_and_matching_queued(client, charity, matching):
    acc, h = charity
    r = client.post("/api/v1/requests", headers=h, json=request_body(handling_required={"sealed_packaging": True}))
    assert r.status_code == 201, r.text
    req = r.json()["request"]
    assert (req["status"], req["version"], req["owner_id"]) == ("OPEN", 1, str(acc.id))
    assert (req["quantity"], req["matched_quantity"], req["remaining_quantity"]) == ("8.00", "0.00", "8.00")
    assert req["urgency"] == "LOW"  # FR-CNM-06 default
    assert req["handling_required"] == {"refrigerated": False, "sealed_packaging": True, "fits_passenger_car": False}
    assert req["matches"] == [] and req["pending_proposals_count"] == 0 and req["allowed_actions"] == ["EDIT", "CLOSE"]
    assert len(req["collection_windows"]) == 1 and req["collection_windows"][0]["start_time"] == "10:00"
    with new_session() as s:
        log = s.execute(select(RequestStatusLog)).scalar_one()
    assert (log.from_status, log.to_status, log.event, log.actor_type, log.actor_id) == (None, "OPEN", "CREATED", "ORGANIZATION", acc.id)
    assert matching.p8 == [uuid.UUID(req["id"])]  # TR4


def test_gr_08_repeated_client_request_id_returns_the_stored_request(client, charity):
    _, h = charity
    body = request_body()
    first = client.post("/api/v1/requests", headers=h, json=body)
    again = client.post("/api/v1/requests", headers=h, json={**body, "quantity": "99"})
    assert (first.status_code, again.status_code) == (201, 200)
    assert again.json()["request"]["id"] == first.json()["request"]["id"]
    assert again.json()["request"]["quantity"] == "8.00"
    assert client.get("/api/v1/requests/mine", headers=h).json()["total"] == 1


def test_fr_cnm_01_only_approved_receivers_create(client, charity, donor):
    _, dh = donor
    assert code(client.post("/api/v1/requests", headers=dh, json=request_body())) == "FORBIDDEN"
    admin = login(client, make_account(role=Role.ADMIN))
    assert code(client.post("/api/v1/requests", headers=admin, json=request_body())) == "FORBIDDEN"
    acc, h = charity
    set_status(acc.id, AccountStatus.SUSPENDED)
    assert client.post("/api/v1/requests", headers=h, json=request_body()).status_code == 403


def test_fr_cnm_02_item_name_optional_and_blank_is_null(client, charity):
    _, h = charity
    assert create(client, h, item_name=None)["item_name"] is None
    assert create(client, h, item_name="   ")["item_name"] is None
    assert create(client, h, item_name="  Rice  ")["item_name"] == "Rice"  # GR-14 trimmed


def test_fr_cnm_02_field_codes(client, charity):
    _, h = charity
    r = client.post("/api/v1/requests", headers=h, json=request_body(category=None, unit=None, quantity=None, item_name="R"))
    assert fields(r) >= {("category", "FIELD_REQUIRED"), ("unit", "FIELD_REQUIRED"), ("quantity", "FIELD_REQUIRED"),
                         ("item_name", "LENGTH_INVALID")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(unit="PIECES", quantity="2.5"))) == {("quantity", "INVALID_FORMAT")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(quantity="8.123"))) == {("quantity", "INVALID_FORMAT")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(quantity="0"))) == {("quantity", "VALUE_OUT_OF_RANGE")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(quantity="100001"))) == {("quantity", "VALUE_OUT_OF_RANGE")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(notes="x" * 501))) == {("notes", "LENGTH_INVALID")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(address_text=" "))) == {("address_text", "FIELD_REQUIRED")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(latitude=None))) == {("latitude", "FIELD_REQUIRED")}
    assert code(client.post("/api/v1/requests", headers=h, json=request_body(category="TOYS"))) == "VALIDATION_ERROR"
    assert code(client.post("/api/v1/requests", headers=h, json=request_body(urgency="URGENT"))) == "VALIDATION_ERROR"
    assert client.get("/api/v1/requests/mine", headers=h).json()["total"] == 0


def test_fr_cnm_06_high_urgency_needs_needed_by_and_open_until_on_or_before_it(client, charity):
    _, h = charity
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(urgency="HIGH"))) == {("needed_by", "FIELD_REQUIRED")}
    r = client.post("/api/v1/requests", headers=h, json=request_body(urgency="HIGH", needed_by=d(2), open_until=d(3)))
    assert fields(r) == {("open_until", "VALUE_OUT_OF_RANGE")}
    ok = create(client, h, urgency="HIGH", needed_by=d(3), open_until=d(3))  # on the same day is allowed
    assert (ok["urgency"], ok["needed_by"], ok["open_until"]) == ("HIGH", d(3), d(3))
    assert create(client, h, urgency="MEDIUM", needed_by=None)["needed_by"] is None


def test_fr_cnm_06_dates_not_before_today(client, charity):
    _, h = charity
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(open_until=d(-1)))) == {("open_until", "START_IN_PAST")}
    r = client.post("/api/v1/requests", headers=h, json=request_body(needed_by=d(-1), open_until=d(0)))
    assert ("needed_by", "START_IN_PAST") in fields(r)
    assert client.post("/api/v1/requests", headers=h, json=request_body(open_until=d(0))).status_code == 201  # today is fine
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(open_until=None))) == {("open_until", "FIELD_REQUIRED")}


def test_fr_cnm_03_windows_none_after_needed_by_but_open_until_does_not_limit_them(client, charity):
    _, h = charity
    late = [{"date": d(4), "start_time": "10:00", "end_time": "11:00"}]
    r = client.post("/api/v1/requests", headers=h, json=request_body(needed_by=d(3), collection_windows=late))
    assert fields(r) == {("collection_windows[0].date", "VALUE_OUT_OF_RANGE")}
    assert create(client, h, open_until=d(1), collection_windows=late)["collection_windows"][0]["date"] == d(4)  # C6


def test_fr_cnm_03_window_rules_part_i_5(client, charity):
    _, h = charity
    w = lambda day, s, e: {"date": d(day), "start_time": s, "end_time": e}  # noqa: E731
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=[]))) == {("collection_windows", "FIELD_REQUIRED")}
    eleven = [w(1 + i // 5, f"{8 + i % 5:02d}:00", f"{8 + i % 5:02d}:30") for i in range(11)]
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=eleven))) == {("collection_windows", "VALUE_OUT_OF_RANGE")}
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=[w(1, "12:00", "11:00")]))) == {
        ("collection_windows[0].end_time", "VALUE_OUT_OF_RANGE")}
    overlap = [w(1, "10:00", "12:00"), w(1, "11:00", "13:00")]
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=overlap))) == {
        ("collection_windows[1]", "VALUE_OUT_OF_RANGE")}
    touching = [w(1, "10:00", "11:00"), w(1, "11:00", "12:00")]
    assert client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=touching)).status_code == 201
    ended = [w(0, "11:00", "12:00")]  # 12:00 in Amman now
    assert fields(client.post("/api/v1/requests", headers=h, json=request_body(collection_windows=ended))) == {
        ("collection_windows[0]", "START_IN_PAST")}


# ---- PFR-CNM-01 read ----------------------------------------------------------------------------------------


def test_pfr_cnm_01_own_list_newest_first_with_effective_filter(client, charity, fixed_clock):
    acc, h = charity
    first = create(client, h, item_name="First", open_until=d(1))
    fixed_clock.advance(minutes=1)
    second = create(client, h, item_name="Second")
    create(client, login(client, make_account(category=OrgCategory.CHARITY)), item_name="Someone else's")
    body = client.get("/api/v1/requests/mine", headers=h).json()
    assert [i["item_name"] for i in body["items"]] == ["Second", "First"] and body["total"] == 2
    item = body["items"][0]
    assert (item["quantity"], item["remaining_quantity"], item["urgency"], item["status"]) == ("8.00", "8.00", "LOW", "OPEN")
    fixed_clock.advance(days=2)  # "First" ended yesterday → effectively EXPIRED
    h = login(client, acc)
    expired = client.get("/api/v1/requests/mine?status=EXPIRED", headers=h).json()["items"]
    open_ = client.get("/api/v1/requests/mine?status=OPEN", headers=h).json()["items"]
    assert [i["id"] for i in expired] == [first["id"]] and [i["id"] for i in open_] == [second["id"]]
    assert expired[0]["status"] == "EXPIRED"
    assert client.get("/api/v1/requests/mine?status=NOPE", headers=h).status_code == 400


def test_gr_13_twenty_per_page(client, charity):
    _, h = charity
    for _ in range(21):
        create(client, h)
    p1 = client.get("/api/v1/requests/mine", headers=h).json()
    p2 = client.get("/api/v1/requests/mine?page=2", headers=h).json()
    assert (len(p1["items"]), len(p2["items"]), p1["total"], p1["page_size"]) == (20, 1, 21, 20)


def test_pfr_cnm_01_detail_owner_and_admin_others_not_found(client, charity, donor):
    _, h = charity
    req = create(client, h)
    mine = client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]
    assert mine["address_text"] == "University St 45, Amman" and mine["allowed_actions"] == ["EDIT", "CLOSE"]
    admin = login(client, make_account(role=Role.ADMIN))
    seen = client.get(f"/api/v1/requests/{req['id']}", headers=admin).json()["request"]
    assert seen["id"] == req["id"] and seen["allowed_actions"] == []
    other = login(client, make_account(category=OrgCategory.CHARITY))
    assert code(client.get(f"/api/v1/requests/{req['id']}", headers=other)) == "NOT_FOUND"  # never 403 (GR-02)
    assert code(client.get(f"/api/v1/requests/{req['id']}", headers=donor[1])) == "FORBIDDEN"  # wrong organization type
    assert code(client.get(f"/api/v1/requests/{uuid.uuid4()}", headers=h)) == "NOT_FOUND"
    assert code(client.get(f"/api/v1/requests/{req['id']}/history", headers=other)) == "NOT_FOUND"
    assert client.get(f"/api/v1/requests/{req['id']}/history", headers=admin).status_code == 200


def test_pfr_cnm_02_requests_carry_no_contact_details(client, charity):
    _, h = charity
    req = create(client, h)
    keys = set(client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"])
    assert not keys & {"phone", "email", "contact_person_name", "owner_name"}
