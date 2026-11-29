"""2.5 acceptance, rejection, confirmation, expiry and P1–P5: FR-AIDM-05/06/07, PFR-AIDM-01, AC-AIDM-119."""

from __future__ import annotations

import threading
import uuid
from datetime import timedelta
from decimal import Decimal as D

from sqlalchemy import select

from app.core import clock
from app.core.audit import ActorType
from app.core.auth.models import Account, AccountStatus
from app.core.db import new_session, unit_of_work
from app.core.errors import AppError
from app.core.permissions import Principal
from app.modules.aidm import engine, service
from app.modules.aidm import internal as I
from app.modules.aidm.models import DonationMatch, MatchStatus, RunKind
from app.modules.cnm.models import Request, RequestMatchEntry
from app.modules.na.models import Notification
from tests.aidm.conftest import all_matches, code, logs, match_for, offer, offer_status, propose, queue, request, run_all, runs


def _status(match_id) -> DonationMatch:  # noqa: ANN001
    with new_session() as s:
        return s.get(DonationMatch, match_id)


def _notes(event: str) -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event)).scalars())


def _accept(client, headers, m):  # noqa: ANN001, ANN201
    return client.post(f"/api/v1/matches/{m.id}/accept", headers=headers)


# ---- first acceptance (FR-AIDM-06) -----------------------------------------------------------------------


def test_fr_aidm_06_first_acceptance_reserves_nothing_and_notifies_the_other(client, donor, charity, ai):
    o, r, m = propose(client, donor, charity)
    res = _accept(client, donor[1], m)
    assert res.status_code == 200 and res.json()["confirmed"] is False
    body = res.json()["match"]
    assert (body["status"], body["can_accept"], body["can_reject"]) == ("DONOR_ACCEPTED", False, False)
    assert offer_status(o["id"]) == "AVAILABLE"
    assert [n.recipient_id for n in _notes("MATCH_ACCEPTED_BY_OTHER")] == [charity[0].id]
    again = _accept(client, donor[1], m)
    assert (again.status_code, code(again)) == (409, "ALREADY_RESPONDED")


def test_fr_aidm_06_a_party_that_accepted_cannot_reject_the_other_can(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity)
    _accept(client, charity[1], m)
    r1 = client.post(f"/api/v1/matches/{m.id}/reject", headers=charity[1], json={})
    assert (r1.status_code, code(r1)) == (409, "ALREADY_RESPONDED")
    r2 = client.post(f"/api/v1/matches/{m.id}/reject", headers=donor[1], json={"reason": "  Too far  "})
    assert r2.status_code == 200
    assert (r2.json()["match"]["status"], r2.json()["match"]["reject_reason"]) == ("REJECTED", "Too far")
    [note] = _notes("MATCH_REJECTED")
    assert (note.recipient_id, note.params["reason"]) == (charity[0].id, "Too far")


def test_fr_aidm_06_reject_reason_over_500_is_refused(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity)
    res = client.post(f"/api/v1/matches/{m.id}/reject", headers=donor[1], json={"reason": "x" * 501})
    assert res.status_code == 400 and res.json()["error"]["fields"] == [{"field": "reason", "code": "LENGTH_INVALID"}]


def test_fr_aidm_06_counterparty_unavailable_offer_unavailable_request_unavailable(client, donor, charity, charity2, donor2, ai):
    o, r, m = propose(client, donor, charity)
    with unit_of_work() as uow:
        uow.session.get(Account, charity[0].id).status = AccountStatus.SUSPENDED.value
    res = _accept(client, donor[1], m)
    assert (res.status_code, code(res)) == (409, "COUNTERPARTY_UNAVAILABLE")

    o2, r2, m2 = propose(client, donor2, charity2)
    client.patch(f"/api/v1/offers/{o2['id']}", headers=donor2[1], json={"expected_version": 1, "notes": "edited"})  # P2 cancels it
    res = _accept(client, charity2[1], m2)
    assert (res.status_code, code(res)) == (409, "INVALID_STATUS")

    o3 = offer(client, donor2[1])
    r3 = request(client, charity2[1], quantity="20")
    queue(RunKind.OFFER, o3["id"])
    run_all()
    m3 = match_for(o3["id"], r3["id"])
    client.post(f"/api/v1/requests/{r3['id']}/close", headers=charity2[1], json={})
    with unit_of_work() as uow:  # simulate a request closed without its P3 having run
        uow.session.get(DonationMatch, m3.id).status = MatchStatus.PENDING.value
        uow.session.get(DonationMatch, m3.id).cancel_reason = None
    res = _accept(client, donor2[1], m3)
    assert (res.status_code, code(res)) == (409, "REQUEST_UNAVAILABLE")


def test_gr_02_only_the_two_parties_read_or_act_others_get_not_found(client, donor, charity, charity2, admin, ai):
    _o, _r, m = propose(client, donor, charity)
    assert client.get(f"/api/v1/matches/{m.id}", headers=charity2[1]).status_code == 404
    assert _accept(client, charity2[1], m).status_code == 404
    assert client.get(f"/api/v1/matches/{m.id}", headers=admin[1]).status_code == 403
    assert client.get(f"/api/v1/admin/matches/{m.id}", headers=admin[1]).status_code == 200
    assert client.get("/api/v1/admin/matches", headers=donor[1]).status_code == 403


# ---- confirmation (FR-AIDM-07, AC-AIDM-119) -----------------------------------------------------------------


def test_fr_aidm_07_second_acceptance_confirms_counts_and_cancels_competitors(client, donor, charity, charity2, ai):
    o = offer(client, donor[1])  # 20 kg
    r = request(client, charity[1])  # 30 kg
    r2 = request(client, charity2[1])
    queue(RunKind.OFFER, o["id"])
    run_all()
    m, other = match_for(o["id"], r["id"]), match_for(o["id"], r2["id"])
    _accept(client, charity[1], m)
    res = _accept(client, donor[1], m)
    assert res.status_code == 200, res.text
    b = res.json()
    assert (b["confirmed"], b["counted_quantity"], b["remaining_quantity"], b["request_status"], b["cancelled_competing_count"]) == \
           (True, "20.00", "10.00", "OPEN", 1)
    assert b["match"]["status"] == "CONFIRMED" and b["match"]["counted_quantity"] == "20.00"
    assert offer_status(o["id"]) == "MATCHED"
    c = _status(other.id)
    assert (c.status, c.cancel_reason) == ("CANCELLED", "COMPETING_OFFER_MATCHED")
    assert {n.recipient_id for n in _notes("MATCH_CANCELLED_COMPETING")} == {donor[0].id, charity2[0].id}
    assert {n.recipient_id for n in _notes("MATCH_CONFIRMED")} == {donor[0].id, charity[0].id}
    assert any(x.kind == "REQUEST" and str(x.target_id) == r["id"] and x.status == "QUEUED" for x in runs())  # TR7


def test_fr_aidm_07_a_fully_covered_request_cancels_its_other_proposals(client, donor, donor2, charity, ai):
    r = request(client, charity[1], quantity="20")
    o1 = offer(client, donor[1])
    o2 = offer(client, donor2[1])
    queue(RunKind.REQUEST, r["id"])
    run_all()
    m1, m2 = match_for(o1["id"], r["id"]), match_for(o2["id"], r["id"])
    _accept(client, donor[1], m1)
    _accept(client, charity[1], m1)
    c = _status(m2.id)
    assert (c.status, c.cancel_reason) == ("CANCELLED", "REQUEST_FULLY_COVERED")
    with new_session() as s:
        assert s.get(Request, uuid.UUID(r["id"])).status == "MATCHED"


def test_fr_aidm_07_a_partly_covered_request_keeps_its_other_proposals(client, donor, donor2, charity, ai):
    r = request(client, charity[1], quantity="50")
    o1, o2 = offer(client, donor[1]), offer(client, donor2[1])
    queue(RunKind.REQUEST, r["id"])
    run_all()
    m1, m2 = match_for(o1["id"], r["id"]), match_for(o2["id"], r["id"])
    _accept(client, donor[1], m1)
    _accept(client, charity[1], m1)
    assert _status(m2.id).status == "PENDING"


def test_fr_aidm_07_counterparty_location_only_after_confirmation(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity)
    before = client.get(f"/api/v1/matches/{m.id}", headers=donor[1]).json()["match"]
    assert before["counterparty_location"] is None
    assert "address" not in str(before["counterparty"]) and "latitude" not in str(before["request"])
    _accept(client, donor[1], m)
    _accept(client, charity[1], m)
    d = client.get(f"/api/v1/matches/{m.id}", headers=donor[1]).json()["match"]
    assert d["counterparty_location"]["address_text"] == "University St 45, Amman"
    c = client.get(f"/api/v1/matches/{m.id}", headers=charity[1]).json()["match"]
    assert c["counterparty_location"]["address_text"] == "12 Rainbow St, Amman"


def test_ac_aidm_119_failure_in_the_confirmation_rolls_everything_back(client, donor, charity, ai, monkeypatch):
    from app.modules.cnm import ledger

    o, r, m = propose(client, donor, charity)
    _accept(client, charity[1], m)

    def broken(*a, **k):  # noqa: ANN002, ANN003, ANN202
        raise AppError("REQUEST_UNAVAILABLE")

    monkeypatch.setattr(ledger, "apply_confirmed_match", broken)
    res = _accept(client, donor[1], m)
    assert (res.status_code, code(res)) == (409, "REQUEST_UNAVAILABLE")
    assert offer_status(o["id"]) == "AVAILABLE" and _status(m.id).status == "RECEIVER_ACCEPTED"


def _principal(account_id) -> Principal:  # noqa: ANN001
    with new_session() as s:
        return Principal.of(s.get(Account, account_id), uuid.uuid4())


def test_ac_aidm_119_simultaneous_final_acceptances_give_one_confirmed_match(client, donor, charity, charity2, ai):
    o = offer(client, donor[1])
    r1, r2 = request(client, charity[1]), request(client, charity2[1])
    queue(RunKind.OFFER, o["id"])
    run_all()
    m1, m2 = match_for(o["id"], r1["id"]), match_for(o["id"], r2["id"])
    _accept(client, charity[1], m1)
    _accept(client, charity2[1], m2)
    barrier, results = threading.Barrier(2), []
    p = _principal(donor[0].id)

    def go(mid) -> None:  # noqa: ANN001
        s = new_session()
        barrier.wait()
        try:
            results.append(service.accept(s, p, mid)["confirmed"])
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(x.id,)) for x in (m1, m2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert True in results and results.count(True) == 1
    assert [x for x in results if x is not True][0] in ("INVALID_STATUS", "OFFER_UNAVAILABLE")
    statuses = sorted(_status(x.id).status for x in (m1, m2))
    assert statuses == ["CANCELLED", "CONFIRMED"]
    assert offer_status(o["id"]) == "MATCHED"
    with new_session() as s:
        assert len(s.execute(select(RequestMatchEntry)).scalars().all()) == 1


def test_fr_aidm_07_both_parties_accepting_at_the_same_moment_confirms_once(client, donor, charity, ai):
    o, _r, m = propose(client, donor, charity)
    barrier, results = threading.Barrier(2), []

    def go(account_id) -> None:  # noqa: ANN001
        s = new_session()
        barrier.wait()
        try:
            results.append(service.accept(s, _principal(account_id), m.id)["confirmed"])
        except Exception as e:  # noqa: BLE001
            results.append(repr(e))
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(a,)) for a in (donor[0].id, charity[0].id)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results, key=str) == [False, True], results
    assert _status(m.id).status == "CONFIRMED" and offer_status(o["id"]) == "MATCHED"


# ---- expiry and window end (FR-AIDM-06, C7) ---------------------------------------------------------------------


def test_fr_aidm_06_expiry_is_effective_at_once_and_recorded_by_the_job(client, donor, charity, ai):
    from tests.aidm.conftest import set_settings
    from tests.conftest import login

    set_settings(proposal_response_hours=12)  # expires before the window ends
    _o, _r, m = propose(client, donor, charity)
    clock.get_clock().set(m.expires_at)
    h = login(client, donor[0])  # the old session went idle while the clock moved
    d = client.get(f"/api/v1/matches/{m.id}", headers=h).json()["match"]
    assert d["status"] == "EXPIRED" and d["can_accept"] is False and d["time_left_seconds"] is None
    res = _accept(client, h, m)
    assert (res.status_code, res.json()["error"]["current_status"]) == (409, "EXPIRED")
    assert engine.expire_matches() == 1
    assert _status(m.id).status == "EXPIRED"
    assert {n.recipient_id for n in _notes("MATCH_EXPIRED")} == {donor[0].id, charity[0].id}


def test_fr_aidm_06_tie_between_expiry_and_window_end_is_expired():
    from datetime import datetime, timezone

    t = datetime(2026, 11, 22, 9, tzinfo=timezone.utc)
    m = DonationMatch(status="PENDING", expires_at=t, viable_until=t)
    assert I.effective_status(m, t) == "EXPIRED" and I.effective_status(m, t - timedelta(seconds=1)) == "PENDING"


def test_fr_aidm_06_window_end_before_expiry_cancels_collection_window_ended(client, donor, charity, ai):
    from tests.aidm.conftest import set_settings
    from tests.conftest import login

    set_settings(proposal_response_hours=48)
    _o, _r, m = propose(client, donor, charity)
    clock.get_clock().set(m.viable_until)
    h = login(client, charity[0])
    d = client.get(f"/api/v1/matches/{m.id}", headers=h).json()["match"]
    assert (d["status"], d["cancel_reason"]) == ("CANCELLED", "COLLECTION_WINDOW_ENDED")
    engine.expire_matches()
    s = _status(m.id)
    assert (s.status, s.cancel_reason) == ("CANCELLED", "COLLECTION_WINDOW_ENDED")
    assert len(_notes("MATCH_CANCELLED_WINDOW_ENDED")) == 2


def test_fr_aidm_06_an_expired_pair_is_blocked_a_window_cancelled_one_is_not(client, donor, charity, ai):
    from tests.aidm.conftest import set_settings

    set_settings(proposal_response_hours=12)
    o, _r, m = propose(client, donor, charity)
    at = clock.utcnow()
    clock.get_clock().set(m.expires_at)
    engine.expire_matches()
    clock.get_clock().set(at)  # the pair would still qualify on its windows
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert [x.status for x in all_matches()] == ["EXPIRED"]


# ---- P1–P5 (FR-AIDM-05) ---------------------------------------------------------------------------------------------


def test_fr_aidm_05_p2_offer_edit_cancels_open_proposals_and_tells_the_charity(client, donor, charity, ai):
    o, _r, m = propose(client, donor, charity)
    res = client.patch(f"/api/v1/offers/{o['id']}", headers=donor[1], json={"expected_version": 1, "notes": "Now with bags"})
    assert res.status_code == 200
    s = _status(m.id)
    assert (s.status, s.cancel_reason) == ("CANCELLED", "OFFER_EDITED")
    [n] = _notes("PROPOSAL_CANCELLED")
    assert (n.recipient_id, n.params["reason"]) == (charity[0].id, "OFFER_EDITED")
    assert [x.cancel_reason for x in logs(m.id) if x.event == "CANCELLED"] == ["OFFER_EDITED"]


def test_fr_aidm_05_p3_request_close_cancels_open_proposals_and_tells_the_donor(client, donor, charity, ai):
    _o, r, m = propose(client, donor, charity)
    assert client.post(f"/api/v1/requests/{r['id']}/close", headers=charity[1], json={}).status_code == 200
    assert _status(m.id).cancel_reason == "REQUEST_CLOSED"
    assert _notes("PROPOSAL_CANCELLED")[0].recipient_id == donor[0].id


def test_fr_aidm_05_p1_suspension_cancels_open_proposals_counterparty_unavailable(client, donor, charity, admin, ai):
    _o, _r, m = propose(client, donor, charity)
    res = client.post(f"/api/v1/admin/accounts/{charity[0].id}/suspend", headers=admin[1], json={"reason": "Checks"})
    assert res.status_code == 200, res.text
    assert _status(m.id).cancel_reason == "ACCOUNT_RESTRICTED"
    assert [n.recipient_id for n in _notes("COUNTERPARTY_UNAVAILABLE")] == [donor[0].id]


def test_fr_aidm_05_p4_donor_cancel_of_a_matched_offer_releases_the_quantity(client, donor, charity, ai):
    o, r, m = propose(client, donor, charity)
    _accept(client, donor[1], m)
    _accept(client, charity[1], m)
    res = client.post(f"/api/v1/offers/{o['id']}/cancel", headers=donor[1], json={"reason": "Spoiled"})
    assert res.status_code == 200, res.text
    s = _status(m.id)
    assert (s.status, s.cancel_reason) == ("CANCELLED", "CANCELLED_BY_DONOR")
    req = client.get(f"/api/v1/requests/{r['id']}", headers=charity[1]).json()["request"]
    assert req["matched_quantity"] == "0.00"
    [n] = _notes("MATCHED_OFFER_CANCELLED")
    assert (n.recipient_id, n.params["reason"]) == (charity[0].id, "Spoiled")
    assert any(x.kind == "REQUEST" and str(x.target_id) == r["id"] for x in runs())  # TR6


def test_fr_aidm_07_p5_completes_the_match_and_the_ledger_entry(client, donor, charity, ai):
    o, _r, m = propose(client, donor, charity)
    _accept(client, donor[1], m)
    _accept(client, charity[1], m)
    with unit_of_work() as uow:
        assert I.complete_confirmed_match(uow.session, uuid.UUID(o["id"]), ActorType.SYSTEM, None) == m.id
    assert _status(m.id).status == "COMPLETED"
    with new_session() as s:
        assert s.execute(select(RequestMatchEntry.state)).scalar_one() == "COMPLETED"


def test_p6_p7_p9_counts_involvement_and_confirmed_match(client, donor, charity, charity2, ai):
    o, r, m = propose(client, donor, charity)
    with new_session() as s:
        assert I.count_open_for_offer(s, uuid.UUID(o["id"])) == 1 and I.count_open_for_request(s, uuid.UUID(r["id"])) == 1
        assert I.is_involved_in_offer(s, charity[0].id, uuid.UUID(o["id"]))
        assert not I.is_involved_in_offer(s, charity2[0].id, uuid.UUID(o["id"]))
        assert I.is_involved_in_request(s, donor[0].id, uuid.UUID(r["id"]))
        assert I.read_match_for_parties(s, m.id, charity2[0].id) is None
        assert I.confirmed_match_for_offer(s, uuid.UUID(o["id"])) is None
    _accept(client, donor[1], m)
    _accept(client, charity[1], m)
    with new_session() as s:
        ref = I.confirmed_match_for_offer(s, uuid.UUID(o["id"]))
        assert (ref.id, ref.receiver_id, ref.status) == (m.id, charity[0].id, "CONFIRMED")
    assert D(1) == 1
