"""2.5 scoring and runs: FR-AIDM-01…05, BR-AIDM-30, AC-AIDM-117/118."""

from __future__ import annotations

from datetime import datetime, time, timedelta
from decimal import Decimal as D

from app.core import clock
from app.core.db import new_session
from app.modules.aidm import engine
from app.modules.aidm import scoring as S
from app.modules.aidm.models import DeferredStatus, MatchingRetryState, MatchStatus, RunKind, RunStatus
from app.modules.na.models import Notification
from tests.aidm.conftest import (
    all_matches,
    d,
    deferred,
    match_for,
    offer,
    propose,
    queue,
    request,
    run_all,
    runs,
    set_settings,
)

W = S.Weights(30, 20, 20, 15, 15)


# ---- pure math (AC-AIDM-117) ---------------------------------------------------------------------------


def test_ac_aidm_117_scores_50_00_proposed_and_49_98_not():
    c = S.Components(D("0.5"), D(1), D(0), D(1), D(0))
    assert S.score(c, W) == D("50.00")
    assert S.score(S.Components(D("0.5"), D("0.999"), D(0), D(1), D(0)), W) == D("49.98")
    assert S.location_component(D("50"), 10, 50) == 0


def test_fr_aidm_03_components_half_up_and_flags():
    assert S.quantity_component(D(20), "KG", D(30), "KG") == (D("0.6667"), "PARTIAL")
    assert S.quantity_component(D(30), "KG", D(30), "KG") == (D("1.0000"), "FULL")
    assert S.quantity_component(D(40), "KG", D(30), "KG") == (D("1.0000"), "OVERSIZED")
    assert S.quantity_component(D(40), "PIECES", D(30), "KG") == (D(0), "DIFFERENT_UNIT")
    assert S.location_component(D("10.00"), 10, 50) == 1
    assert S.location_component(D("30.00"), 10, 50) == D("0.5000")
    assert [S.urgency_component(u) for u in ("LOW", "MEDIUM", "HIGH")] == [D(0), D("0.5"), D(1)]


def test_fr_aidm_02_haversine_two_decimals_and_approximate_km():
    assert S.haversine_km(31.95, 35.92, 31.95, 35.92) == D("0.00")
    assert S.haversine_km(31.95, 35.91, 31.99, 35.88) == D("5.27")
    assert (S.approx_km(D("0.99")), S.approx_km(D("1.49")), S.approx_km(D("1.50"))) == (0, 1, 2)


def test_fr_aidm_02_overlap_ignores_ended_windows_and_counts_in_progress_in_full():
    day = datetime(2026, 11, 22).date()
    now = clock.amman_to_utc(day, time(11, 0))  # 11:00 Amman
    o = [S.Window(day, time(9, 0), time(12, 0)), S.Window(day, time(13, 0), time(15, 0))]
    r = [S.Window(day, time(10, 0), time(10, 50)), S.Window(day, time(10, 0), time(14, 0))]
    found = S.overlaps(o, r, now, 30)
    assert sorted((f.start, f.end, f.minutes) for f in found) == [(time(10), time(12), 120), (time(13), time(14), 60)]
    assert S.best_overlap(found).minutes == 120
    assert S.viable_until(found) == clock.amman_to_utc(day, time(14, 0))
    assert S.overlaps(o, r, now, 121) == []


# ---- runs (FR-AIDM-01/02/04) ------------------------------------------------------------------------------------


def test_fr_aidm_01_a_run_proposes_a_qualifying_pair_with_every_input_stored(client, donor, charity, ai):
    o, r, m = propose(client, donor, charity)
    assert m.status == MatchStatus.PENDING
    assert (m.comp_s, m.comp_q, m.comp_l, m.comp_a, m.comp_u) == (D(1), D("0.6667"), D(1), D(1), D(0))
    assert m.score == D("78.33") and m.quantity_fit == "PARTIAL" and m.suitability_source == "AI"
    assert (m.w_s, m.w_q, m.w_l, m.w_a, m.w_u, m.min_score_used) == (30, 20, 20, 15, 15, 50)
    assert m.best_overlap_minutes == 120 and m.viable_until == clock.amman_to_utc(datetime(2026, 11, 22).date(), time(12))
    assert m.expires_at == clock.utcnow() + timedelta(hours=24)
    assert m.ai_reason == "Rice vs Rice"
    assert m.explanation_status == "DONE" and m.explanation_source == "TEMPLATE"
    [run] = [x for x in runs() if x.kind == RunKind.OFFER]
    assert run.status == RunStatus.DONE and run.proposals_created == 1 and m.run_id == run.id


def test_fr_aidm_01_a_proposal_reserves_nothing_and_changes_no_status(client, donor, charity, ai):
    o, r, m = propose(client, donor, charity)
    assert client.get(f"/api/v1/offers/{o['id']}", headers=donor[1]).json()["offer"]["status"] == "AVAILABLE"
    req = client.get(f"/api/v1/requests/{r['id']}", headers=charity[1]).json()["request"]
    assert (req["status"], req["matched_quantity"]) == ("OPEN", "0.00")


def test_fr_aidm_04_one_grouped_match_proposed_per_account_per_run(client, donor, charity, charity2, ai):
    o = offer(client, donor[1])
    request(client, charity[1])
    request(client, charity[1], item_name="Basmati rice")
    request(client, charity2[1])
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert len(all_matches()) == 3
    with new_session() as s:
        notes = s.query(Notification).filter(Notification.event_code == "MATCH_PROPOSED").all()
    by = {n.recipient_id: n.params["count"] for n in notes}
    assert by == {donor[0].id: 3, charity[0].id: 2, charity2[0].id: 1}
    assert {n.target_type for n in notes} == {"MATCHES"}


def test_fr_aidm_02_hard_rules_category_distance_overlap_handling(client, donor, charity, ai):
    o = offer(client, donor[1])
    request(client, charity[1], category="FRESH_PRODUCE")  # other category
    request(client, charity[1], latitude=32.5, longitude=35.92)  # ~61 km > 50
    request(client, charity[1], collection_windows=[{"date": d(1), "start_time": "11:40", "end_time": "13:00"}])  # 20 min overlap
    request(client, charity[1], collection_windows=[{"date": d(2), "start_time": "10:00", "end_time": "12:00"}])  # other date
    request(client, charity[1], handling_required={"refrigerated": True})  # unanswered = No
    ok = request(client, charity[1], handling_required={"sealed_packaging": True})
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert [m.request_id for m in all_matches()] == [__import__("uuid").UUID(ok["id"])]


def test_fr_aidm_02_no_hard_rule_on_units_different_unit_scores_q_zero(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity, request={"unit": "BOXES", "quantity": "5", "urgency": "HIGH", "needed_by": d(3)})
    assert m.quantity_fit == "DIFFERENT_UNIT" and m.comp_q == 0 and m.score == D("80.00")


def test_fr_aidm_04_nothing_below_the_minimum_is_stored_and_never_reaches_the_ai(client, donor, charity, ai):
    set_settings(min_match_score=90)
    o = offer(client, donor[1])
    request(client, charity[1])  # max with S = 1 is 78.33 < 90
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert all_matches() == [] and ai.calls == []


def test_fr_aidm_03_category_only_when_a_name_is_missing_no_ai_call(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity, request={"item_name": None, "quantity": "20"})
    assert m.suitability_source == "CATEGORY_ONLY" and m.comp_s == D("0.5") and ai.calls == []


def test_fr_aidm_03_different_type_scores_s_half(client, donor, charity, ai):
    ai.mode = "different"
    _o, _r, m = propose(client, donor, charity, request={"quantity": "20"})
    assert (m.comp_s, m.suitability_source, m.score) == (D("0.5"), "AI", D("70.00"))


def test_br_aidie_04_names_are_masked_before_the_ai(client, donor, charity, ai):
    o = offer(client, donor[1], item_name="Rice call 0791234567")
    request(client, charity[1], item_name="Rice for ali@x.org")
    queue(RunKind.OFFER, o["id"])
    run_all()
    sent = ai.calls[0][0]
    assert "0791234567" not in sent.offer_item_name and "ali@x.org" not in sent.request_item_name
    assert sent.pair_key == "p0" and sent.category_code == "PACKAGED_FOOD"


def test_fr_aidm_01_one_queued_run_per_target(client, donor, ai):
    o = offer(client, donor[1])
    queue(RunKind.OFFER, o["id"])
    queue(RunKind.OFFER, o["id"])
    assert len([x for x in runs() if x.status == RunStatus.QUEUED and str(x.target_id) == o["id"]]) == 1


def test_fr_aidm_01_ineligible_offer_or_restricted_owner_gets_nothing(client, donor, charity, ai):
    from app.core.auth.models import Account, AccountStatus
    from app.core.db import unit_of_work

    o = offer(client, donor[1])
    request(client, charity[1])
    with unit_of_work() as uow:
        uow.session.get(Account, charity[0].id).status = AccountStatus.SUSPENDED.value
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert all_matches() == []


def test_fr_aidm_05_rejected_or_expired_pairs_are_never_proposed_again_cancelled_may(client, donor, charity, ai):
    o, r, m = propose(client, donor, charity)
    assert client.post(f"/api/v1/matches/{m.id}/reject", headers=charity[1], json={}).status_code == 200
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert len(all_matches()) == 1


def test_fr_aidm_03_a_stale_pair_is_discarded_and_re_run(client, donor, charity, ai, monkeypatch):
    o = offer(client, donor[1])
    r = request(client, charity[1])
    real = engine.save_proposal

    def edit_then_save(c, cfg, run_id, kind):  # the request changes between scoring and saving
        client.patch(f"/api/v1/requests/{r['id']}", headers=charity[1], json={"expected_version": 1, "quantity": "40"})
        monkeypatch.setattr(engine, "save_proposal", real)
        return real(c, cfg, run_id, kind)

    monkeypatch.setattr(engine, "save_proposal", edit_then_save)
    queue(RunKind.OFFER, o["id"])
    run_all()
    m = match_for(o["id"], r["id"])
    assert m is not None and m.remaining_used == D(40)  # the re-run scored the current values
    assert m.comp_q == D("0.5000")


def test_pfr_aidm_04_a_run_uses_the_settings_read_at_its_start(client, donor, charity, ai):
    set_settings(weight_s=20, weight_q=30, proposal_response_hours=2)
    _o, _r, m = propose(client, donor, charity)
    assert (m.w_s, m.w_q) == (20, 30)
    assert m.expires_at == clock.utcnow() + timedelta(hours=2)


def test_fr_aidm_01_an_unexpected_error_requeues_then_fails_after_5(client, donor, ai, monkeypatch):
    o = offer(client, donor[1])
    queue(RunKind.OFFER, o["id"])
    monkeypatch.setattr(engine, "gather", lambda *a: (_ for _ in ()).throw(RuntimeError("boom")))
    for _ in range(6):
        engine.run_once()
    last = runs()[-1]
    assert (last.status, last.attempts) == (RunStatus.FAILED, 5)


# ---- AI down: fallback and deferral (BR-AIDM-30, AC-AIDM-118) ------------------------------------------------------


def _state() -> MatchingRetryState:
    with new_session() as s:
        return s.get(MatchingRetryState, 1)


def test_ac_aidm_118_exact_figures(client, donor, charity, charity2, ai):
    """With the AI down: a pair scoring 65 (S 1) / 50 (S 0.5) is proposed as FALLBACK; one scoring
    55 / 40 is deferred, and the first retry after recovery proposes it."""
    set_settings(min_match_score=50, near_distance_km=1, max_distance_km=50)
    o = offer(client, donor[1], quantity="30")  # Q = 1 → 20 points
    # Pair A: 30·S + 20 + 20·L + 15 + 0: L = 0 → S1 65 / S0.5 50 (distance ≥ max is excluded, so use L≈0 at 49 km)
    a = request(client, charity[1], latitude=31.95 + 49.0 / 111.19, longitude=35.92)  # ~49 km → L ≈ 0.0204
    # Pair B: weights make it 55 / 40: urgency LOW, quantity on another unit (Q 0) → 30·S + 0 + 20·L + 15
    b = request(client, charity2[1], unit="BOXES", quantity="5", latitude=31.95 + 25.5 / 111.19, longitude=35.92)
    ai.mode = "down"
    queue(RunKind.OFFER, o["id"])
    run_all()
    ma, mb = match_for(o["id"], a["id"]), match_for(o["id"], b["id"])
    assert ma is not None and ma.suitability_source == "FALLBACK" and D(50) <= ma.score < D("50.5")
    assert mb is None
    [row] = deferred()
    assert (row.status, str(row.request_id)) == (DeferredStatus.PENDING, b["id"])
    st = _state()
    assert st.ai_available is False and st.next_check_at == clock.utcnow() + timedelta(minutes=5)

    # Still down at the first check → wait 10 min; then the AI recovers.
    clock.get_clock().advance(minutes=5)
    assert engine.deferred_tick() == "still-down"
    assert _state().next_check_at == clock.utcnow() + timedelta(minutes=10)
    ai.mode = "same"
    clock.get_clock().advance(minutes=10)
    assert engine.deferred_tick() == "recovered"
    run_all()
    mb = match_for(o["id"], b["id"])
    assert mb is not None and mb.suitability_source == "AI" and mb.comp_s == 1 and D(55) <= mb.score < D("55.5")
    assert deferred()[0].status == DeferredStatus.RESOLVED_PROPOSED


def test_br_aidm_30_waits_grow_5_10_20_40_60_and_stay(client, donor, charity, ai):
    ai.mode = "down"
    engine.mark_ai_down()
    waits = []
    for _ in range(6):
        clock.get_clock().set(_state().next_check_at)
        engine.deferred_tick()
        waits.append(int((_state().next_check_at - clock.utcnow()).total_seconds() // 60))
    assert waits == [10, 20, 40, 60, 60, 60]


def test_br_aidm_30_fallback_proposals_are_never_rescored(client, donor, charity, ai):
    ai.mode = "down"
    o, r, m = propose(client, donor, charity, request={"quantity": "20"})
    assert m.suitability_source == "FALLBACK"
    ai.mode = "same"
    clock.get_clock().advance(minutes=5)
    engine.deferred_tick()
    run_all()
    assert [x.suitability_source for x in all_matches()] == ["FALLBACK"]


def test_br_aidm_30_an_invalid_answer_is_retried_after_15_min_three_times_then_category_only(client, donor, charity, ai):
    set_settings(near_distance_km=1, max_distance_km=50)
    o = offer(client, donor[1], quantity="30")
    b = request(client, charity[1], unit="BOXES", quantity="5", latitude=31.95 + 25.5 / 111.19, longitude=35.92)  # 55 / 40
    ai.mode = "invalid"
    queue(RunKind.OFFER, o["id"])
    run_all()
    [row] = deferred()
    assert (row.invalid_attempts, row.next_try_at) == (1, clock.utcnow() + timedelta(minutes=15))
    for tries in (2, 3):
        clock.get_clock().advance(minutes=15)
        assert engine.deferred_tick() == "queued"
        run_all()
        if tries == 2:
            assert deferred()[0].invalid_attempts == 2
    row = deferred()[0]
    assert row.status == DeferredStatus.RESOLVED_NO_MATCH  # category-only S = 0.5 → 40 < 50
    assert match_for(o["id"], b["id"]) is None


def test_br_aidm_30_a_deferred_pair_whose_offer_ended_is_closed_ineligible(client, donor, charity, ai):
    set_settings(near_distance_km=1, max_distance_km=50)
    o = offer(client, donor[1], quantity="30")
    request(client, charity[1], unit="BOXES", quantity="5", latitude=31.95 + 25.5 / 111.19, longitude=35.92)
    ai.mode = "down"
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert client.post(f"/api/v1/offers/{o['id']}/cancel", headers=donor[1], json={"reason": "gone"}).status_code == 200
    ai.mode = "same"
    clock.get_clock().advance(minutes=5)
    engine.deferred_tick()
    run_all()
    assert deferred()[0].status == DeferredStatus.INELIGIBLE
