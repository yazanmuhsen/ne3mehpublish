"""Module 2.9: FR-DHT-01…05 (history views, filters, sort, timeline, ownership)."""

from __future__ import annotations

import uuid
from datetime import time

from app.core import clock
from app.core.audit import ActorType
from app.core.db import unit_of_work
from app.modules.aidm import internal as I
from app.modules.dcm import transitions as T
from tests.aidm.conftest import admin, ai, charity, charity2, donor, propose, reset_matching_state  # noqa: F401
from tests.cnm.conftest import tick
from tests.conftest import login
from tests.dcc.conftest import code


def _donation(client, donor, charity, **over):  # noqa: ANN001, ANN003, ANN201
    """A confirmed donation; returns (match id, offer id)."""
    o, _r, m = propose(client, donor, charity, **over)
    tick()
    client.post(f"/api/v1/matches/{m.id}/accept", headers=charity[1])
    tick()
    client.post(f"/api/v1/matches/{m.id}/accept", headers=donor[1])
    tick()
    return str(m.id), o["id"]


def _ids(client, h, **params):  # noqa: ANN001, ANN003, ANN201
    r = client.get("/api/v1/donations", headers=h, params=params)
    assert r.status_code == 200, r.text
    return [i["id"] for i in r.json()["items"]]


def _complete(offer_id, donor_id, charity_id):  # noqa: ANN001
    with unit_of_work() as uow:
        oid = uuid.UUID(offer_id)
        T.mark_collected(uow.session, oid, donor_id)
        T.mark_completed(uow.session, oid, ActorType.ORGANIZATION, charity_id)
        I.complete_confirmed_match(uow.session, oid, ActorType.ORGANIZATION, charity_id)


def test_fr_dht_01_02_views_active_completed_cancelled_proposals_are_not_donations(client, donor, charity, ai):
    active, _ = _donation(client, donor, charity)
    done, done_offer = _donation(client, donor, charity, offer={"item_name": "Pasta"}, request={"item_name": "Pasta"})
    _complete(done_offer, donor[0].id, charity[0].id)
    cancelled, cancelled_offer = _donation(client, donor, charity, offer={"item_name": "Lentils"}, request={"item_name": "Lentils"})
    client.post(f"/api/v1/offers/{cancelled_offer}/cancel", headers=donor[1], json={"reason": "Spoiled"})
    _o, _r, proposal = propose(client, donor, charity, offer={"item_name": "Sugar"}, request={"item_name": "Sugar"})
    client.post(f"/api/v1/matches/{proposal.id}/reject", headers=charity[1], json={})  # never confirmed
    h = donor[1]
    assert _ids(client, h) == [active]
    assert _ids(client, h, view="COMPLETED") == [done]
    assert _ids(client, h, view="CANCELLED") == [cancelled]
    assert client.get(f"/api/v1/donations/{proposal.id}", headers=h).status_code == 404


def test_fr_dht_04_filters_combine_category_and_confirmation_dates(client, donor, charity, ai):
    rice, _ = _donation(client, donor, charity)  # confirmed 2026-11-21 (Amman)
    clock.get_clock().advance(days=3)
    dh, ch = login(client, donor[0]), login(client, charity[0])
    window = [{"date": "2026-11-25", "start_time": "10:00", "end_time": "12:00"}]
    apples, _ = _donation(client, (donor[0], dh), (charity[0], ch),
                          offer={"item_name": "Apples", "category": "FRESH_PRODUCE", "expiry_date": "2026-12-30",
                                 "availability_start": "2026-11-24", "availability_end": "2026-11-27", "collection_windows": window},
                          request={"item_name": "Apples", "category": "FRESH_PRODUCE", "open_until": "2026-11-27", "collection_windows": window})
    assert _ids(client, dh) == [apples, rice]  # newest first by default
    assert _ids(client, dh, sort="confirmed_at_asc") == [rice, apples]
    assert _ids(client, dh, category="FRESH_PRODUCE") == [apples]
    assert _ids(client, dh, **{"from": "2026-11-22"}) == [apples]
    assert _ids(client, dh, to="2026-11-21") == [rice]
    assert _ids(client, dh, **{"from": "2026-11-21", "to": "2026-11-21", "category": "PACKAGED_FOOD"}) == [rice]
    assert _ids(client, dh, **{"from": "2026-11-21", "to": "2026-11-21", "category": "FRESH_PRODUCE"}) == []
    assert _ids(client, dh, offer_status="MATCHED") == [apples, rice]
    bad = client.get("/api/v1/donations", headers=dh, params={"from": "2026-11-25", "to": "2026-11-21"})
    assert bad.json()["error"]["fields"] == [{"field": "to", "code": "VALUE_OUT_OF_RANGE"}]
    assert client.get("/api/v1/donations", headers=dh, params={"sort": "name"}).status_code == 400


def test_fr_dht_04_date_bounds_use_the_amman_calendar_day(client, donor, charity, ai):
    clock.get_clock().set(clock.amman_to_utc(clock.amman_today(), time(23, 30)))  # 23:30 Amman = 21:30 UTC
    dh, ch = login(client, donor[0]), login(client, charity[0])
    late, _ = _donation(client, (donor[0], dh), (charity[0], ch))
    assert _ids(client, dh, to="2026-11-21") == [late]
    assert _ids(client, dh, **{"from": "2026-11-22"}) == []


def test_fr_dht_05_own_donations_only_administrators_see_all_and_filter_by_account(client, donor, charity, charity2, admin, ai):
    mine, _ = _donation(client, donor, charity)
    theirs, _ = _donation(client, donor, charity2, offer={"item_name": "Pasta"}, request={"item_name": "Pasta"})
    assert _ids(client, charity[1]) == [mine]
    assert _ids(client, charity[1], account_id=str(charity2[0].id)) == [mine]  # ignored for organizations
    assert client.get(f"/api/v1/donations/{theirs}", headers=charity[1]).status_code == 404
    assert sorted(_ids(client, admin[1])) == sorted([mine, theirs])
    assert _ids(client, admin[1], account_id=str(charity2[0].id)) == [theirs]
    page = client.get(f"/api/v1/donations/{mine}", headers=admin[1]).json()["donation"]
    assert page["conversation"]["can_read"] is False  # messages per GR-16


def test_fr_dht_03_detail_quantities_names_and_a_merged_timeline(client, donor, charity, ai):
    did, _ = _donation(client, donor, charity)
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=donor[1],
                json={"transport_method": "CHARITY_COLLECTS", "date": "2026-11-22", "start_time": "10:30", "location_text": "Gate 2"})
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    tick()
    client.post(f"/api/v1/donations/{did}/confirmations", headers=donor[1], json={"answer": "HANDED_OVER"})
    tick()
    client.post(f"/api/v1/donations/{did}/confirmations", headers=charity[1],
                json={"answer": "RECEIVED", "received_quantity": "18", "note": "2 kg short"})
    page = client.get(f"/api/v1/donations/{did}", headers=charity[1]).json()["donation"]
    assert (page["offer_quantity"], page["counted_quantity"], page["received_quantity"]) == ("20.00", "20.00", "18.00")
    assert (page["donor"]["name"], page["receiver"]["name"], page["offer_status"], page["view"]) == \
           ("Jasmine Restaurant", "Al-Khair Charity", "COMPLETED", "COMPLETED")
    events = [(e["source"], e["event"]) for e in page["timeline"]]
    for expected in [("MATCH", "PROPOSED"), ("MATCH", "CONFIRMED"), ("ARRANGEMENT", "PROPOSED"), ("ARRANGEMENT", "AGREED"),
                     ("CONFIRMATION", "HANDED_OVER"), ("CONFIRMATION", "RECEIVED"), ("OFFER", "COLLECTED"), ("OUTCOME", "COMPLETED")]:
        assert expected in events, expected
    ats = [e["at"] for e in page["timeline"]]
    assert ats == sorted(ats, reverse=True)
    assert (page["timeline"][-1]["event"], page["timeline"][-1]["actor_name"]) == ("PROPOSED", "System")


def test_fr_dht_01_donation_records_are_never_deleted(client, donor, charity, ai):
    did, _ = _donation(client, donor, charity)
    for path in (f"/api/v1/donations/{did}", f"/api/v1/matches/{did}"):
        assert client.delete(path, headers=donor[1]).status_code in (404, 405)  # no delete endpoint exists
    assert client.get(f"/api/v1/donations/{did}", headers=donor[1]).status_code == 200


def test_fr_dht_05_volunteer_providers_are_refused(client, ai):
    from app.core.auth.models import Category as OrgCategory
    from tests.conftest import make_account

    h = login(client, make_account(category=OrgCategory.SCHOOL))
    r = client.get("/api/v1/donations", headers=h)
    assert (r.status_code, code(r)) == (403, "FORBIDDEN")
