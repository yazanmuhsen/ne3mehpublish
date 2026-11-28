"""Edit and cancel (FR-DCM-04, AC-DCM-22, AC-DCM-27, AC-DCM-40, GR-07, GR-08)."""

from __future__ import annotations

import threading
import uuid

from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.auth.models import AccountStatus, Category as OrgCategory
from app.core.db import new_session, unit_of_work
from app.modules.dcm import transitions as T
from app.modules.dcm.models import Offer, OfferEdit, OfferEditChange, OfferStatusLog, OfferWindow
from app.modules.na.models import Notification
from tests.conftest import login, make_account, set_status
from tests.dcm.conftest import code, create, d, fields


def _patch(client, h, offer, **body):  # noqa: ANN001, ANN202
    return client.patch(f"/api/v1/offers/{offer['id']}", headers=h, json={"expected_version": offer["version"], **body})


def _notices(account_id) -> list[Notification]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.recipient_id == account_id)).scalars())


def test_fr_dcm_04_edit_saves_with_edit_record_and_version(client, donor, matching):
    acc, h = donor
    o = create(client, h)
    r = _patch(client, h, o, quantity="35", notes="Boxes of 10")
    assert r.status_code == 200 and r.json()["offer"]["version"] == 2 and r.json()["cancelled_proposals_count"] == 0
    with new_session() as s:
        [edit] = s.execute(select(OfferEdit)).scalars().all()
        changes = {c.field_name: (c.old_value, c.new_value) for c in s.execute(select(OfferEditChange)).scalars()}
    assert (edit.kind, edit.actor_type, edit.actor_id) == ("EDIT", "ORGANIZATION", acc.id)
    assert changes == {"quantity": ("40.00", "35.00"), "notes": (None, "Boxes of 10")}  # GR-10 old and new values
    assert len(matching.p8) == 2  # TR1 at create, TR3 after the edit


def test_gr_08_no_op_edit_changes_nothing(client, donor):
    _, h = donor
    o = create(client, h)
    r = _patch(client, h, o, quantity=40, item_name="Rice meals", collection_windows=o["collection_windows"] and
               [{k: w[k] for k in ("date", "start_time", "end_time")} for w in o["collection_windows"]])
    assert r.status_code == 200 and r.json()["offer"]["version"] == 1
    with new_session() as s:
        assert s.execute(select(OfferEdit)).first() is None


def test_fr_dcm_04_11_stale_version_offer_changed(client, donor):
    _, h = donor
    o = create(client, h)
    assert _patch(client, h, o, quantity="30").status_code == 200
    r = _patch(client, h, o, quantity="20")  # still version 1
    assert r.status_code == 409 and code(r) == "OFFER_CHANGED" and r.json()["error"]["current_version"] == 2


def test_fr_dcm_04_edit_validates_like_create(client, donor):
    _, h = donor
    o = create(client, h)
    assert fields(_patch(client, h, o, quantity="0")) == {("quantity", "VALUE_OUT_OF_RANGE")}
    assert fields(_patch(client, h, o, availability_end=d(5))) == {("availability_end", "VALUE_OUT_OF_RANGE")}  # past food expiry


def test_part1_s5_edit_keeps_an_ended_unchanged_window_and_the_stored_start(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h, availability_start=d(0), availability_end=d(3), expiry_date=d(3),
               collection_windows=[{"date": d(0), "start_time": "12:30", "end_time": "13:00"}, {"date": d(2), "start_time": "10:00", "end_time": "11:00"}])
    fixed_clock.advance(days=1)  # day 1: window 0 has ended, the start date is in the past
    h = login(client, acc)  # a day later the session has idled out (NFR-SEC-04)
    windows = [{k: w[k] for k in ("date", "start_time", "end_time")} for w in o["collection_windows"]]
    r = _patch(client, h, o, notes="still here", collection_windows=windows)
    assert r.status_code == 200, r.text
    assert [w["id"] for w in r.json()["offer"]["collection_windows"]] == [w["id"] for w in o["collection_windows"]]
    moved = [windows[0] | {"start_time": "12:00"}, windows[1]]  # changing the ended window → refused
    assert fields(_patch(client, h, r.json()["offer"], collection_windows=moved)) == {("collection_windows[0]", "START_IN_PAST")}


def test_gr_11_replaced_windows_are_kept_as_history(client, donor):
    _, h = donor
    o = create(client, h)
    r = _patch(client, h, o, collection_windows=[{"date": d(2), "start_time": "09:00", "end_time": "10:00"}])
    assert [w["date"] for w in r.json()["offer"]["collection_windows"]] == [d(2)]
    with new_session() as s:
        rows = s.execute(select(OfferWindow).where(OfferWindow.offer_id == uuid.UUID(o["id"]))).scalars().all()
        change = s.execute(select(OfferEditChange).where(OfferEditChange.field_name == "collection_windows")).scalar_one()
    assert len(rows) == 2 and sum(w.removed_at is not None for w in rows) == 1
    assert change.old_value == f"{d(1)} 10:00–12:00" and change.new_value == f"{d(2)} 09:00–10:00"


def test_fr_dcm_04_only_the_owner_edits(client, donor):
    _, h = donor
    o = create(client, h)
    other = login(client, make_account())
    assert code(_patch(client, other, o, quantity="1")) == "NOT_FOUND"
    assert code(client.patch(f"/api/v1/offers/{uuid.uuid4()}", headers=h, json={"expected_version": 1, "quantity": "1"})) == "NOT_FOUND"


def test_ac_dcm_22_edit_cancels_both_open_proposals_and_notifies_after_commit(client, donor, matching):
    _, h = donor
    charities = [make_account(category=OrgCategory.CHARITY) for _ in range(2)]
    matching.recipients = [c.id for c in charities]
    o = create(client, h)
    r = _patch(client, h, o, quantity="30")
    assert r.status_code == 200 and r.json()["cancelled_proposals_count"] == 2
    assert matching.p2 == [(uuid.UUID(o["id"]), "OFFER_EDITED")]
    for c in charities:
        [n] = _notices(c.id)
        assert (n.event_code, n.params, n.target_type) == ("PROPOSAL_CANCELLED", {"reason": "OFFER_EDITED"}, "OFFER")


def test_ac_dcm_22_failed_proposal_cancel_rolls_the_edit_back(client, donor, matching):
    _, h = donor
    charity = make_account(category=OrgCategory.CHARITY)
    matching.recipients = [charity.id]
    o = create(client, h)
    matching.fail = True
    r = _patch(client, h, o, quantity="30")
    assert r.status_code == 500
    with new_session() as s:
        offer = s.get(Offer, uuid.UUID(o["id"]))
        assert (offer.version, str(offer.quantity)) == (1, "40.00")
        assert s.execute(select(OfferEdit)).first() is None
    assert _notices(charity.id) == []  # nothing sent for a change that did not happen (GR-07)


def test_ac_dcm_27_edit_and_final_acceptance_at_the_same_moment_one_wins(app, donor):
    acc, h = donor
    for _ in range(4):
        o = create(TestClient(app), h)
        barrier, results = threading.Barrier(2), {}

        def edit() -> None:
            c = TestClient(app, raise_server_exceptions=False)
            barrier.wait()
            results["edit"] = c.patch(f"/api/v1/offers/{o['id']}", headers=h, json={"expected_version": 1, "quantity": "30"}).status_code

        def accept() -> None:
            barrier.wait()
            with unit_of_work() as uow:
                results["match"] = T.mark_matched(uow.session, uuid.UUID(o["id"]), acc.id)

        threads = [threading.Thread(target=edit), threading.Thread(target=accept)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        with new_session() as s:
            offer = s.get(Offer, uuid.UUID(o["id"]))
        if results["match"]:  # the acceptance won: the edit was refused and changed nothing
            assert results["edit"] == 409 and offer.status == "MATCHED" and str(offer.quantity) == "40.00"
        else:  # the edit won: the offer is still AVAILABLE (2.5 sees its proposal cancelled by P2)
            assert results["edit"] == 200 and offer.status == "AVAILABLE" and offer.version == 2
        # never both
        assert not (results["match"] and results["edit"] == 200)


def test_ac_dcm_40_an_offer_past_its_end_date_is_refused_for_edit(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    fixed_clock.advance(days=3)  # end date d(2) has passed; the job has not run
    h = login(client, acc)
    r = _patch(client, h, o, notes="late")
    assert r.status_code == 409 and code(r) == "INVALID_STATUS" and r.json()["error"]["current_status"] == "EXPIRED"
    assert client.get(f"/api/v1/offers/{o['id']}", headers=h).json()["offer"]["status"] == "EXPIRED"
    with new_session() as s:
        assert s.get(Offer, uuid.UUID(o["id"])).status == "AVAILABLE"  # only effective until the job records it


def test_fr_dcm_04_edit_only_while_available(client, donor):
    _, h = donor
    o = create(client, h)
    with unit_of_work() as uow:
        T.mark_matched(uow.session, uuid.UUID(o["id"]), uuid.uuid4())
    r = _patch(client, h, o, notes="x")
    assert r.status_code == 409 and r.json()["error"]["current_status"] == "MATCHED"


def test_fr_dcm_04_cancel_available_runs_p2_with_reason(client, donor, matching):
    acc, h = donor
    charity = make_account(category=OrgCategory.CHARITY)
    matching.recipients = [charity.id]
    o = create(client, h)
    r = client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h, json={"reason": "  Given away  "})
    assert r.status_code == 200
    body = r.json()
    assert (body["offer"]["status"], body["cancelled_proposals_count"], body["match_cancelled"]) == ("CANCELLED", 1, False)
    assert matching.p2 == [(uuid.UUID(o["id"]), "OFFER_CANCELLED")] and matching.p4 == []
    with new_session() as s:
        log = s.execute(select(OfferStatusLog).where(OfferStatusLog.event == "CANCELLED")).scalar_one()
    assert (log.from_status, log.reason, log.actor_id) == ("AVAILABLE", "Given away", acc.id)
    assert [n.event_code for n in _notices(charity.id)] == ["PROPOSAL_CANCELLED"]


def test_fr_dcm_04_cancel_matched_runs_p4_and_tells_the_charity(client, donor, matching):
    _, h = donor
    charity = make_account(category=OrgCategory.CHARITY)
    matching.recipients = [charity.id]
    o = create(client, h)
    with unit_of_work() as uow:
        T.mark_matched(uow.session, uuid.UUID(o["id"]), charity.id)
    r = client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h, json={"reason": "Truck broke down"})
    assert r.status_code == 200 and r.json()["match_cancelled"] is True and r.json()["offer"]["status"] == "CANCELLED"
    assert matching.p4 == [(uuid.UUID(o["id"]), "Truck broke down")] and matching.p2 == []
    [n] = _notices(charity.id)
    assert (n.event_code, n.params) == ("MATCHED_OFFER_CANCELLED", {"reason": "Truck broke down"})


def test_fr_dcm_04_cancel_rules(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    r = client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h, json={"reason": "x" * 501})
    assert r.status_code == 400 and fields(r) == {("reason", "LENGTH_INVALID")}
    assert client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h).status_code == 200  # reason optional, body optional
    r = client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h, json={})
    assert r.status_code == 409 and r.json()["error"]["current_status"] == "CANCELLED"  # final
    expired = create(client, h)
    fixed_clock.advance(days=3)
    h = login(client, acc)
    assert client.post(f"/api/v1/offers/{expired['id']}/cancel", headers=h).json()["error"]["current_status"] == "EXPIRED"


def test_gr_03_a_suspended_donor_cannot_edit(client, donor):
    acc, h = donor
    o = create(client, h)
    set_status(acc.id, AccountStatus.SUSPENDED)
    assert code(_patch(client, h, o, notes="x")) == "ACCOUNT_SUSPENDED"
