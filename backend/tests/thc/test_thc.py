"""Module 2.7: FR-THC-04/05/06, AC-THC-01/02/03, D-23…D-25, FR-NA-03.1. Clock: 2026-11-21 09:00 UTC (12:00 Amman);
the agreed time is tomorrow 10:30 Amman = 2026-11-22 07:30 UTC."""

from __future__ import annotations

import uuid
from datetime import UTC, datetime, timedelta
from decimal import Decimal

from sqlalchemy import select

from app.core import clock
from app.core.audit import AdminActionLog
from app.core.auth.models import Account, AccountStatus
from app.core.db import new_session, unit_of_work
from app.modules.aidm.models import DonationMatch, MatchingRun
from app.modules.cnm.models import Request, RequestMatchEntry
from app.modules.dcm.models import Offer
from app.modules.thc import jobs
from app.modules.thc.models import DonationOutcome
from tests.aidm.conftest import propose
from tests.cnm.conftest import tick
from tests.dcc.conftest import code, crid, notes, proposal
from tests.thc.conftest import confirm

AGREED = datetime(2026, 11, 22, 7, 30, tzinfo=UTC)


def _offer(did) -> Offer:  # noqa: ANN001
    with new_session() as s:
        return s.get(Offer, s.get(DonationMatch, uuid.UUID(did)).offer_id)


def _match(did) -> DonationMatch:  # noqa: ANN001
    with new_session() as s:
        return s.get(DonationMatch, uuid.UUID(did))


def _outcome(did) -> DonationOutcome | None:  # noqa: ANN001
    with new_session() as s:
        return s.get(DonationOutcome, uuid.UUID(did))


def _page(client, h, did):  # noqa: ANN001, ANN201
    return client.get(f"/api/v1/donations/{did}", headers=h).json()["donation"]


def _boxes_donation(client, donor, charity):  # noqa: ANN001, ANN201
    """10 boxes of milk, an agreed arrangement tomorrow 10:30."""
    _o, _r, m = propose(client, donor, charity, offer={"item_name": "Milk", "quantity": "10", "unit": "BOXES"},
                        request={"item_name": "Milk", "quantity": "10", "unit": "BOXES"})
    client.post(f"/api/v1/matches/{m.id}/accept", headers=charity[1])
    client.post(f"/api/v1/matches/{m.id}/accept", headers=donor[1])
    did = str(m.id)
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/proposals", headers=donor[1], json=proposal())
    tick()
    client.post(f"/api/v1/donations/{did}/arrangement/accept", headers=charity[1], json={"expected_version": 1})
    return did


def _tick(did) -> list[str]:  # noqa: ANN001
    return jobs.tick_donation(uuid.UUID(did))


# ---- confirmations (FR-THC-04) -----------------------------------------------------------------------------------------


def test_fr_thc_04_confirmations_only_after_an_agreed_arrangement(client, donor, donation):
    r = confirm(client, donor[1], donation["id"], answer="HANDED_OVER")
    assert (r.status_code, code(r)) == (409, "INVALID_STATUS")
    assert "CONFIRM_HANDED_OVER" not in _page(client, donor[1], donation["id"])["allowed_actions"]


def test_fr_thc_04_each_side_has_its_own_answers(client, donor, charity, agreed):
    r = confirm(client, donor[1], agreed["id"], answer="RECEIVED", received_quantity="20")
    assert r.json()["error"]["fields"] == [{"field": "answer", "code": "INVALID_FORMAT"}]
    r = confirm(client, charity[1], agreed["id"], answer="HANDED_OVER")
    assert r.json()["error"]["fields"] == [{"field": "answer", "code": "INVALID_FORMAT"}]
    r = confirm(client, charity[1], agreed["id"], answer="DID_NOT_HAPPEN", reason="  ")
    assert r.json()["error"]["fields"] == [{"field": "reason", "code": "REASON_REQUIRED"}]


def test_ac_thc_01_handed_over_then_received_9_of_10_with_a_note_completes(client, donor, charity, ai):
    did = _boxes_donation(client, donor, charity)
    r = confirm(client, donor[1], did, answer="HANDED_OVER")
    assert r.status_code == 200 and r.json()["donation"]["offer_status"] == "COLLECTED"
    assert code(confirm(client, donor[1], did, answer="HANDED_OVER")) == "ALREADY_RESPONDED"
    r = confirm(client, charity[1], did, answer="RECEIVED", received_quantity="9")
    assert r.json()["error"]["fields"] == [{"field": "note", "code": "FIELD_REQUIRED"}]
    r = confirm(client, charity[1], did, answer="RECEIVED", received_quantity="9", note="One box was damaged.")
    page = r.json()["donation"]
    assert (page["offer_status"], page["match_status"], page["view"], page["received_quantity"]) == ("COMPLETED", "COMPLETED", "COMPLETED", "9.00")
    assert page["outcome"]["outcome"] == "COMPLETED" and page["outcome"]["actor_type"] == "ORGANIZATION"
    assert [c["answer"] for c in page["confirmations"]] == ["HANDED_OVER", "RECEIVED"]
    with new_session() as s:
        assert s.execute(select(RequestMatchEntry.state)).scalar_one() == "COMPLETED"  # I4 through P5
    assert {n.recipient_id for n in notes("DONATION_COMPLETED")} == {donor[0].id, charity[0].id}


def test_ac_thc_01_if_the_charity_confirms_first_t8_and_t11_run_together(client, donor, charity, agreed):
    r = confirm(client, charity[1], agreed["id"], answer="RECEIVED", received_quantity="20")
    assert r.json()["donation"]["offer_status"] == "MATCHED"  # waits for the donor
    r = confirm(client, donor[1], agreed["id"], answer="HANDED_OVER")
    assert r.json()["donation"]["offer_status"] == "COMPLETED"
    with new_session() as s:
        from app.modules.dcm.models import OfferStatusLog

        events = s.execute(select(OfferStatusLog.event).where(OfferStatusLog.offer_id == _offer(agreed["id"]).id)
                           .order_by(OfferStatusLog.created_at)).scalars().all()
    assert events[-2:] == ["COLLECTED", "COMPLETED"]


def test_fr_thc_04_received_quantity_rules(client, donor, charity, ai):
    did = _boxes_donation(client, donor, charity)
    for qty, code_ in (("11", "VALUE_OUT_OF_RANGE"), ("0", "VALUE_OUT_OF_RANGE"), ("9.5", "INVALID_FORMAT"), (None, "FIELD_REQUIRED")):
        body = {"answer": "RECEIVED", "note": "x"} | ({"received_quantity": qty} if qty is not None else {})
        r = confirm(client, charity[1], did, **body)
        assert r.json()["error"]["fields"] == [{"field": "received_quantity", "code": code_}], qty


# ---- Under Review (FR-THC-06, AC-THC-03) ------------------------------------------------------------------------------


def test_ac_thc_03_did_not_happen_then_admin_cancels_releases_quantity_and_reruns_matching(client, donor, charity, admin, agreed):
    did = agreed["id"]
    r = confirm(client, charity[1], did, answer="DID_NOT_HAPPEN", reason="Nobody came at 10:30.")
    page = r.json()["donation"]
    assert page["offer_status"] == "UNDER_REVIEW" and page["under_review"]["route"] == "DID_NOT_HAPPEN"
    assert {n.recipient_id for n in notes("DONATION_UNDER_REVIEW")} == {donor[0].id, charity[0].id, admin[0].id}
    no_reason = client.post(f"/api/v1/admin/donations/{did}/cancel", headers=admin[1], json={"reason": " "})
    assert no_reason.json()["error"]["fields"] == [{"field": "reason", "code": "REASON_REQUIRED"}]
    tick()
    r = client.post(f"/api/v1/admin/donations/{did}/cancel", headers=admin[1], json={"reason": "Confirmed with both: no handoff."})
    page = r.json()["donation"]
    assert (page["offer_status"], page["match_status"], page["view"]) == ("CANCELLED", "CANCELLED", "CANCELLED")
    assert page["outcome"] == {**page["outcome"], "outcome": "FAILED_COLLECTION", "actor_type": "ADMIN", "reason": "Confirmed with both: no handoff."}
    assert _match(did).cancel_reason == "CANCELLED_BY_ADMIN"
    with new_session() as s:
        req = s.get(Request, uuid.UUID(agreed["request"]["id"]))
        assert (req.matched_quantity, req.status) == (Decimal("0.00"), "OPEN")  # quantity released
        assert any(x.kind == "REQUEST" and x.target_id == req.id for x in s.execute(select(MatchingRun)).scalars())  # matching re-run
        assert s.execute(select(AdminActionLog.action)).scalars().all() == ["DONATION_CANCELLED"]
    assert {n.recipient_id for n in notes("DONATION_RESOLVED")} == {donor[0].id, charity[0].id}


def test_fr_thc_06_conflicting_answers_go_to_under_review_from_collected(client, donor, charity, agreed):
    confirm(client, donor[1], agreed["id"], answer="HANDED_OVER")
    r = confirm(client, charity[1], agreed["id"], answer="DID_NOT_HAPPEN", reason="We received nothing.")
    assert r.json()["donation"]["under_review"]["route"] == "CONFLICT"


def test_fr_thc_06_under_review_missing_positive_answer_completes_automatically(client, donor, charity, agreed):
    did = agreed["id"]
    confirm(client, donor[1], did, answer="HANDED_OVER")
    clock.get_clock().advance(hours=48, minutes=1)
    assert "UNDER_REVIEW_CONFIRMATION_TIMEOUT" in _tick(did)
    from tests.conftest import login

    h = login(client, charity[0])
    r = confirm(client, h, did, answer="RECEIVED", received_quantity="20")
    page = r.json()["donation"]
    assert page["offer_status"] == "COMPLETED" and page["outcome"]["actor_type"] == "SYSTEM"  # T13 SYSTEM


def test_fr_thc_06_while_under_review_only_messages_and_the_missing_confirmation(client, donor, charity, agreed):
    did = agreed["id"]
    confirm(client, charity[1], did, answer="DID_NOT_HAPPEN", reason="Nobody came.")
    assert client.put(f"/api/v1/donations/{did}/handoff-contact", headers=donor[1],
                      json={"name": "New Driver", "phone": "0790000000"}).status_code == 409
    assert client.post(f"/api/v1/donations/{did}/messages", headers=donor[1],
                       json={"client_request_id": crid(), "body": "I was there"}).status_code == 201
    assert "CONFIRM_HANDED_OVER" in _page(client, donor[1], did)["allowed_actions"]


# ---- timers (FR-THC-06, AC-THC-02, FR-NA-03.1) --------------------------------------------------------------------------


def test_fr_na_03_1_collection_reminders_24_h_and_2_h_before_once_each(client, donor, charity, agreed):
    did = agreed["id"]
    assert _tick(did) == ["COLLECTION_REMINDER_24"]  # 22.5 h before
    assert _tick(did) == []
    clock.get_clock().set(AGREED - timedelta(hours=2))
    assert _tick(did) == ["COLLECTION_REMINDER_2"]
    assert len(notes("COLLECTION_REMINDER")) == 4  # two reminders × two parties
    clock.get_clock().set(AGREED)
    assert sorted(_tick(did)) == ["CONFIRM_HANDOFF_DONOR", "CONFIRM_HANDOFF_RECEIVER"]
    assert _tick(did) == []


def test_ac_dcc_03_reminders_pause_while_a_change_is_pending(client, donor, charity, agreed):
    tick()
    r = client.post(f"/api/v1/donations/{agreed['id']}/arrangement/proposals", headers=charity[1],
                    json=proposal(start_time="11:30", expected_version=2))
    assert r.json()["arrangement"]["status"] == "PROPOSED"
    assert _tick(agreed["id"]) == []


def test_ac_thc_02_only_the_donor_confirms_reminder_at_24_h_under_review_at_48_h(client, donor, charity, agreed):
    did = agreed["id"]
    clock.get_clock().set(AGREED + timedelta(hours=1))
    from tests.conftest import login

    r = confirm(client, login(client, donor[0]), did, answer="HANDED_OVER")  # the old session went idle while the clock moved
    assert r.status_code == 200, r.text
    first = clock.utcnow()
    clock.get_clock().set(first + timedelta(hours=23, minutes=59))
    assert "CONFIRMATION_REMINDER" not in _tick(did)
    clock.get_clock().set(first + timedelta(hours=24))
    assert "CONFIRMATION_REMINDER" in _tick(did)
    assert [n.recipient_id for n in notes("CONFIRMATION_REMINDER")] == [charity[0].id]
    clock.get_clock().set(first + timedelta(hours=48))
    assert "UNDER_REVIEW_CONFIRMATION_TIMEOUT" in _tick(did)
    assert _offer(did).status == "UNDER_REVIEW"
    assert _tick(did) == []  # timers stop while Under Review


def test_fr_thc_06_no_confirmation_48_h_after_the_agreed_time(client, agreed):
    clock.get_clock().set(AGREED + timedelta(hours=47, minutes=59))
    assert "UNDER_REVIEW_NO_CONFIRMATION" not in _tick(agreed["id"])
    clock.get_clock().set(AGREED + timedelta(hours=48))
    assert "UNDER_REVIEW_NO_CONFIRMATION" in _tick(agreed["id"])


def test_fr_thc_06_no_agreed_arrangement_7_days_after_confirmation(client, donation):
    confirmed = _match(donation["id"]).confirmed_at
    clock.get_clock().set(confirmed + timedelta(days=7) - timedelta(minutes=1))
    assert _tick(donation["id"]) == []
    clock.get_clock().set(confirmed + timedelta(days=7))
    assert _tick(donation["id"]) == ["UNDER_REVIEW_NO_ARRANGEMENT"]


def test_fr_thc_06_a_restricted_party_counts_as_silent(client, donor, charity, agreed):
    did = agreed["id"]
    clock.get_clock().set(AGREED + timedelta(hours=1))
    from tests.conftest import login

    r = confirm(client, login(client, donor[0]), did, answer="HANDED_OVER")  # the old session went idle while the clock moved
    assert r.status_code == 200, r.text
    with unit_of_work() as uow:
        uow.session.get(Account, charity[0].id).status = AccountStatus.SUSPENDED.value
    clock.get_clock().advance(hours=48)
    assert "UNDER_REVIEW_CONFIRMATION_TIMEOUT" in _tick(did)
    assert charity[0].id not in {n.recipient_id for n in notes("CONFIRMATION_REMINDER")}  # 2.8 sends it nothing


# ---- administrator actions (FR-THC-06, D-24, D-25) ---------------------------------------------------------------------


def test_d_24_extend_keeps_under_review_reminds_the_missing_side_and_sets_a_new_deadline(client, donor, charity, admin, agreed):
    did = agreed["id"]
    confirm(client, donor[1], did, answer="DID_NOT_HAPPEN", reason="Charity did not come.")
    r = client.post(f"/api/v1/admin/donations/{did}/extend", headers=admin[1], json={"reason": "Waiting for the charity."})
    page = r.json()["donation"]
    assert page["offer_status"] == "UNDER_REVIEW"
    assert datetime.fromisoformat(page["under_review"]["review_deadline_at"]) == clock.utcnow() + timedelta(hours=48)
    assert [n.recipient_id for n in notes("CONFIRMATION_REMINDER")] == [charity[0].id]
    assert {n.recipient_id for n in notes("DONATION_EXTENDED")} == {donor[0].id, charity[0].id}
    assert {"ADMIN_EXTEND", "ADMIN_COMPLETE", "ADMIN_CANCEL"} <= set(_page(client, admin[1], did)["allowed_actions"])


def test_fr_thc_06_admin_marks_completed_t13_plus_p5(client, donor, charity, admin, agreed):
    did = agreed["id"]
    confirm(client, charity[1], did, answer="DID_NOT_HAPPEN", reason="Not received.")
    r = client.post(f"/api/v1/admin/donations/{did}/complete", headers=admin[1], json={"reason": "The donor showed the receipt."})
    page = r.json()["donation"]
    assert (page["offer_status"], page["match_status"]) == ("COMPLETED", "COMPLETED")
    assert (page["outcome"]["outcome"], page["outcome"]["actor_type"]) == ("COMPLETED", "ADMIN")
    again = client.post(f"/api/v1/admin/donations/{did}/complete", headers=admin[1], json={"reason": "again"})
    assert (again.status_code, code(again)) == (409, "INVALID_STATUS")


def test_d_25_admin_moves_to_under_review_only_with_an_open_report(client, donor, charity, admin, agreed):
    did = agreed["id"]
    r = client.post(f"/api/v1/admin/donations/{did}/under-review", headers=admin[1], json={"reason": "Checking."})
    assert (r.status_code, code(r)) == (409, "NO_OPEN_REPORT")
    client.post(f"/api/v1/donations/{did}/reports", headers=charity[1],
                json={"client_request_id": crid(), "problem_type": "CONDUCT", "description": "Rude driver at pickup."})
    r = client.post(f"/api/v1/admin/donations/{did}/under-review", headers=admin[1], json={"reason": "Handling the report."})
    assert r.json()["donation"]["under_review"]["route"] == "ADMIN_REPORT"
    assert client.post(f"/api/v1/admin/donations/{did}/under-review", headers=donor[1], json={"reason": "x"}).status_code == 403


def test_fr_thc_05_donor_cancelling_a_matched_offer_records_outcome_cancelled(client, donor, donation):
    r = client.post(f"/api/v1/offers/{donation['offer']['id']}/cancel", headers=donor[1], json={"reason": "Spoiled."})
    assert r.status_code == 200, r.text
    o = _outcome(donation["id"])
    assert (o.outcome, o.reason, o.actor_type) == ("CANCELLED", "Spoiled.", "ORGANIZATION")


def test_fr_thc_06_admin_under_review_list_with_age_and_highlight_after_5_days(client, donor, charity, admin, agreed):
    confirm(client, charity[1], agreed["id"], answer="DID_NOT_HAPPEN", reason="Nobody came.")
    items = client.get("/api/v1/donations?under_review=true", headers=admin[1]).json()["items"]
    assert [(i["id"], i["under_review_age_hours"], i["highlight"]) for i in items] == [(agreed["id"], 0, False)]
    clock.get_clock().advance(days=5, hours=1)
    from tests.conftest import login

    items = client.get("/api/v1/donations?under_review=true", headers=login(client, admin[0])).json()["items"]
    assert (items[0]["under_review_age_hours"], items[0]["highlight"]) == (121, True)


def test_gr_06_both_confirmations_at_the_same_moment_complete_once(client, donor, charity, agreed):
    import threading

    from app.core.errors import AppError
    from app.core.permissions import Principal
    from app.modules.thc import service

    did = uuid.UUID(agreed["id"])
    barrier, results = threading.Barrier(2), []

    def go(account_id, answer, qty) -> None:  # noqa: ANN001
        s = new_session()
        with new_session() as r:
            p = Principal.of(r.get(Account, account_id), uuid.uuid4())
        barrier.wait()
        try:
            results.append(service.confirm(s, p, did, answer, qty, None, None)["donation"]["offer_status"])
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(donor[0].id, "HANDED_OVER", None)),
               threading.Thread(target=go, args=(charity[0].id, "RECEIVED", "20"))]
    for th in threads:
        th.start()
    for th in threads:
        th.join()
    assert "COMPLETED" in results, results
    assert _offer(agreed["id"]).status == "COMPLETED" and _outcome(agreed["id"]).outcome == "COMPLETED"
