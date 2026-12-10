"""Create (FR-DCM-01..03, Part I §5, GR-02, GR-08, Q-19 field codes)."""

from __future__ import annotations

import threading
import uuid

from fastapi.testclient import TestClient
from sqlalchemy import func, select

from app.core.auth.models import AccountStatus, Category as OrgCategory, Role
from app.core.db import new_session
from app.modules.dcm.models import Offer, OfferStatusLog
from tests.conftest import login, make_account
from tests.dcm.conftest import code, create, d, fields, offer_body


def _count() -> int:
    with new_session() as s:
        return s.execute(select(func.count()).select_from(Offer)).scalar_one()


def test_fr_dcm_01_created_available_with_log_and_matching_request(client, donor, matching):
    acc, h = donor
    o = create(client, h, item_name="  Rice meals ")
    assert (o["status"], o["version"], o["origin"], o["owner_id"]) == ("AVAILABLE", 1, "MANUAL", str(acc.id))
    assert o["item_name"] == "Rice meals" and o["quantity"] == "40.00"  # trimmed (GR-14), decimal string (C1)
    assert o["handling"] == {"refrigerated": True, "sealed_packaging": None, "fits_passenger_car": False}
    with new_session() as s:
        [log] = s.execute(select(OfferStatusLog)).scalars().all()
    assert (log.from_status, log.to_status, log.event, log.actor_type, log.actor_id) == (None, "AVAILABLE", "CREATED", "ORGANIZATION", acc.id)
    assert matching.p8 == [uuid.UUID(o["id"])]  # TR1


def test_fr_dcm_01_4_repeat_client_request_id_returns_the_same_offer(client, donor):
    _, h = donor
    body = offer_body()
    first = client.post("/api/v1/offers", headers=h, json=body)
    again = client.post("/api/v1/offers", headers=h, json=body | {"item_name": "Something else"})
    assert first.status_code == 201 and again.status_code == 200
    assert again.json()["offer"]["id"] == first.json()["offer"]["id"] and again.json()["offer"]["item_name"] == "Rice meals"
    assert _count() == 1


def test_gr_08_same_client_request_id_at_the_same_moment_creates_one(app, donor):
    _, h = donor
    body, barrier, results = offer_body(), threading.Barrier(2), []

    def go() -> None:
        c = TestClient(app, raise_server_exceptions=False)
        barrier.wait()
        results.append(c.post("/api/v1/offers", headers=h, json=body).status_code)

    threads = [threading.Thread(target=go) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == [200, 201] and _count() == 1


def test_gr_02_only_approved_donators_create(client, fixed_clock):
    for category in (OrgCategory.CHARITY, OrgCategory.SCHOOL, OrgCategory.INDEPENDENT_VOLUNTEER):
        r = client.post("/api/v1/offers", headers=login(client, make_account(category=category)), json=offer_body())
        assert r.status_code == 403 and code(r) == "FORBIDDEN", category
    r = client.post("/api/v1/offers", headers=login(client, make_account(status=AccountStatus.PENDING)), json=offer_body())
    assert code(r) == "ACCOUNT_NOT_APPROVED"
    assert code(client.post("/api/v1/offers", headers=login(client, make_account(role=Role.ADMIN)), json=offer_body())) == "FORBIDDEN"
    assert client.post("/api/v1/offers", json=offer_body()).status_code == 401
    assert _count() == 0


def test_fr_dcm_02_one_item_required_fields(client, donor):
    _, h = donor
    r = client.post("/api/v1/offers", headers=h, json={"client_request_id": str(uuid.uuid4())})
    assert r.status_code == 400 and code(r) == "VALIDATION_ERROR"
    assert fields(r) >= {("item_name", "FIELD_REQUIRED"), ("category", "FIELD_REQUIRED"), ("quantity", "FIELD_REQUIRED"),
                         ("unit", "FIELD_REQUIRED"), ("availability_start", "FIELD_REQUIRED"), ("availability_end", "FIELD_REQUIRED"),
                         ("pickup_address_text", "FIELD_REQUIRED"), ("pickup_latitude", "FIELD_REQUIRED"),
                         ("collection_windows", "FIELD_REQUIRED")}


def test_fr_dcm_02_item_name_length(client, donor):
    _, h = donor
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(item_name=" a "))) == {("item_name", "LENGTH_INVALID")}
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(item_name="x" * 101))) == {("item_name", "LENGTH_INVALID")}


def test_fr_dcm_02_2_quantity_zero_negative_too_big_or_not_numeric(client, donor):
    _, h = donor
    for q in ("0", "-3", "100000.01"):
        assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(quantity=q, unit="KG"))) == {("quantity", "VALUE_OUT_OF_RANGE")}, q
    r = client.post("/api/v1/offers", headers=h, json=offer_body(quantity="ten"))
    assert r.status_code == 400 and fields(r) == {("quantity", "INVALID_FORMAT")}
    assert create(client, h, quantity="100000", unit="KG")["quantity"] == "100000.00"


def test_part1_s5_whole_pieces_and_boxes_two_decimals_for_kg(client, donor):
    _, h = donor
    for unit in ("PIECES", "BOXES"):
        assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(quantity="2.5", unit=unit))) == {("quantity", "INVALID_FORMAT")}
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(quantity="1.255", unit="KG"))) == {("quantity", "INVALID_FORMAT")}
    assert create(client, h, quantity=12.25, unit="LITRES")["quantity"] == "12.25"  # a JSON number is accepted too (C1)
    assert create(client, h, quantity="3.0", unit="BOXES")["quantity"] == "3.00"


def test_fr_dcm_02_4_food_needs_expiry_not_in_the_past(client, donor):
    _, h = donor
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(expiry_date=None))) == {("expiry_date", "FIELD_REQUIRED")}
    r = client.post("/api/v1/offers", headers=h, json=offer_body(expiry_date=d(-1)))
    assert ("expiry_date", "START_IN_PAST") in fields(r)
    non_food = create(client, h, category="CLOTHING", expiry_date=d(5))
    assert non_food["expiry_date"] is None  # expiry applies to food only


def test_fr_dcm_02_5_availability_dates(client, donor):
    _, h = donor
    r = client.post("/api/v1/offers", headers=h, json=offer_body(availability_start=d(-1), collection_windows=[{"date": d(1), "start_time": "10:00", "end_time": "11:00"}]))
    assert fields(r) == {("availability_start", "START_IN_PAST")}
    r = client.post("/api/v1/offers", headers=h, json=offer_body(availability_start=d(2), availability_end=d(1)))
    assert ("availability_end", "VALUE_OUT_OF_RANGE") in fields(r)  # end before start (Q-20)
    r = client.post("/api/v1/offers", headers=h, json=offer_body(expiry_date=d(1), availability_end=d(2)))
    assert fields(r) == {("availability_end", "VALUE_OUT_OF_RANGE")}  # food: end on or before expiry (02.9)
    assert create(client, h, expiry_date=d(2), availability_end=d(2))["availability_end"] == d(2)


def test_fr_dcm_02_5_same_day_offer_allowed_q_20(client, donor):
    _, h = donor  # Q-20: end on or after start, so cooked food can be offered for one day only
    o = create(client, h, availability_start=d(1), availability_end=d(1), expiry_date=d(1),
               collection_windows=[{"date": d(1), "start_time": "18:00", "end_time": "20:00"}])
    assert (o["availability_start"], o["availability_end"]) == (d(1), d(1))
    today = create(client, h, availability_start=d(0), availability_end=d(0), expiry_date=d(0),
                   collection_windows=[{"date": d(0), "start_time": "23:00", "end_time": "23:30"}])
    assert today["availability_end"] == d(0)


def test_fr_dcm_02_6_notes_at_most_500(client, donor):
    _, h = donor
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(notes="x" * 501))) == {("notes", "LENGTH_INVALID")}
    assert create(client, h, notes="   ")["notes"] is None


def test_fr_dcm_03_pickup_location(client, donor):
    _, h = donor
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(pickup_address_text="x" * 201))) == {("pickup_address_text", "LENGTH_INVALID")}
    r = client.post("/api/v1/offers", headers=h, json=offer_body(pickup_latitude=91))
    assert r.status_code == 400 and fields(r) == {("pickup_latitude", "VALUE_OUT_OF_RANGE")}


def test_fr_dcm_03_windows_count_and_dates(client, donor):
    _, h = donor
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=[]))) == {("collection_windows", "FIELD_REQUIRED")}
    eleven = [{"date": d(1), "start_time": f"{8 + i:02d}:00", "end_time": f"{8 + i:02d}:30"} for i in range(11)]
    assert ("collection_windows", "VALUE_OUT_OF_RANGE") in fields(client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=eleven)))
    r = client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=[{"date": d(5), "start_time": "10:00", "end_time": "11:00"}]))
    assert fields(r) == {("collection_windows[0].date", "VALUE_OUT_OF_RANGE")}  # outside availability
    r = client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=[{"date": d(1), "start_time": "11:00", "end_time": "11:00"}]))
    assert fields(r) == {("collection_windows[0].end_time", "VALUE_OUT_OF_RANGE")}
    r = client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=[{"date": d(1), "start_time": "9:00", "end_time": "11:00"}]))
    assert r.status_code == 400 and fields(r) == {("collection_windows[0].start_time", "INVALID_FORMAT")}


def test_part1_s5_windows_overlap_refused_touching_allowed(client, donor):
    _, h = donor
    overlap = [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}, {"date": d(1), "start_time": "11:59", "end_time": "13:00"}]
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=overlap))) == {("collection_windows[1]", "VALUE_OUT_OF_RANGE")}
    touching = [{"date": d(1), "start_time": "10:00", "end_time": "12:00"}, {"date": d(1), "start_time": "12:00", "end_time": "13:00"}]
    assert len(create(client, h, collection_windows=touching)["collection_windows"]) == 2


def test_part1_s5_ended_window_refused_in_progress_accepted(client, donor):
    _, h = donor  # now: 12:00 in Amman on day 0
    ended = [{"date": d(0), "start_time": "09:00", "end_time": "11:00"}]
    assert fields(client.post("/api/v1/offers", headers=h, json=offer_body(collection_windows=ended))) == {("collection_windows[0]", "START_IN_PAST")}
    in_progress = [{"date": d(0), "start_time": "11:00", "end_time": "13:00"}]
    assert create(client, h, collection_windows=in_progress)["collection_windows"][0]["start_time"] == "11:00"


def test_gr_04_unknown_fields_and_bad_types_refused(client, donor):
    _, h = donor
    assert client.post("/api/v1/offers", headers=h, json=offer_body(status="MATCHED")).status_code == 400
    r = client.post("/api/v1/offers", headers=h, json=offer_body(handling={"refrigerated": "yes"}))
    assert r.status_code == 400 and fields(r) == {("handling.refrigerated", "INVALID_FORMAT")}
    assert client.post("/api/v1/offers", headers=h, json=offer_body(category="TOYS")).status_code == 400
    assert _count() == 0
