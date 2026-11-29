"""2.5 reads, browse, settings, administrators and explanations: PFR-AIDM-01…05, FR-AIDM-03 (explanation)."""

from __future__ import annotations

import uuid

from sqlalchemy import select

from app.core.ai.interface import Explanation, ExplanationSource
from app.core.audit import AdminActionLog
from app.core.db import new_session
from app.core.settings import MatchingSettingLog
from app.modules.aidm import explain
from app.modules.aidm.models import RunKind
from tests.aidm.conftest import code, d, match_for, offer, propose, queue, request, run_all


# ---- inbox and ranked lists (PFR-AIDM-02, C9, C10) -----------------------------------------------------------


def test_pfr_aidm_02_inbox_filters_and_needs_my_response_soonest_closing_first(client, donor, charity, charity2, ai):
    o = offer(client, donor[1], collection_windows=[{"date": d(1), "start_time": "10:00", "end_time": "12:00"},
                                                    {"date": d(2), "start_time": "10:00", "end_time": "12:00"}])
    late = request(client, charity[1], collection_windows=[{"date": d(2), "start_time": "10:00", "end_time": "12:00"}])
    soon = request(client, charity2[1])  # tomorrow's window closes first
    queue(RunKind.OFFER, o["id"])
    run_all()
    m_late, m_soon = match_for(o["id"], late["id"]), match_for(o["id"], soon["id"])
    inbox = client.get("/api/v1/matches/inbox", headers=donor[1]).json()
    assert [i["id"] for i in inbox["items"]] == [str(m_soon.id), str(m_late.id)]
    assert inbox["items"][0]["needs_my_response"] is True and inbox["items"][0]["closes_because"] == "WINDOWS"
    client.post(f"/api/v1/matches/{m_soon.id}/accept", headers=donor[1])
    client.post(f"/api/v1/matches/{m_late.id}/reject", headers=donor[1], json={})
    get = lambda f: [i["id"] for i in client.get(f"/api/v1/matches/inbox?filter={f}", headers=donor[1]).json()["items"]]  # noqa: E731
    assert get("NEEDS_RESPONSE") == [] and get("WAITING") == [str(m_soon.id)] and get("CLOSED") == [str(m_late.id)]
    assert get("CONFIRMED") == []
    assert client.get("/api/v1/matches/inbox?filter=BAD", headers=donor[1]).status_code == 400


def test_fr_aidm_03_ranking_per_offer_score_then_needed_by(client, donor, charity, charity2, ai):
    o = offer(client, donor[1])
    low = request(client, charity[1], urgency="LOW")
    high = request(client, charity2[1], urgency="HIGH", needed_by=d(3))
    queue(RunKind.OFFER, o["id"])
    run_all()
    items = client.get(f"/api/v1/offers/{o['id']}/matches", headers=donor[1]).json()["items"]
    assert [i["request"]["id"] for i in items] == [high["id"], low["id"]]
    assert items[0]["score"] > items[1]["score"]
    assert client.get(f"/api/v1/requests/{high['id']}/matches", headers=charity2[1]).json()["total"] == 1
    assert client.get(f"/api/v1/offers/{o['id']}/matches", headers=charity[1]).status_code == 403
    assert client.get(f"/api/v1/requests/{high['id']}/matches", headers=charity[1]).status_code == 404


def test_pfr_aidm_01_detail_public_fields_score_explanation_distance_no_address(client, donor, charity, ai):
    _o, _r, m = propose(client, donor, charity)
    body = client.get(f"/api/v1/matches/{m.id}", headers=charity[1]).json()["match"]
    assert body["my_side"] == "RECEIVER" and body["score"] == 78.33
    assert body["components"] == {"suitability": 1.0, "quantity": 0.6667, "location": 1.0, "availability": 1.0, "urgency": 0.0}
    assert body["weights"]["suitability"] == 30 and body["quantity_fit"] == "PARTIAL"
    assert body["explanation"]["source"] == "TEMPLATE" and body["explanation"]["template_params"]["points"]["quantity"] == 13.33
    assert body["approx_distance_km"] == 0 and body["current_fit"] == {"remaining_quantity": "30.00", "would_count": "20.00"}
    assert body["counterparty"]["name"] == "Jasmine Restaurant" and body["counterparty"]["tags"][0]["code"] == "VERIFIED"
    assert body["counterparty"]["rating"] is None
    text = str(body)
    assert "pickup_address" not in text and "pickup_latitude" not in text and "phone" not in text and "email" not in text
    assert body["status_history"][0]["event"] == "PROPOSED" and body["time_left_seconds"] > 0


# ---- browse (PFR-AIDM-03) ------------------------------------------------------------------------------------


def test_pfr_aidm_03_browse_newest_first_category_distance_and_my_proposal(client, donor, donor2, charity, ai):
    first = offer(client, donor[1])
    second = offer(client, donor2[1], item_name="Apples", category="FRESH_PRODUCE", expiry_date=d(5), pickup_latitude=32.04)
    r = request(client, charity[1])
    queue(RunKind.OFFER, first["id"])
    run_all()
    res = client.get("/api/v1/browse/offers", headers=charity[1]).json()
    assert [i["id"] for i in res["items"]] == [second["id"], first["id"]] and res["featured"] == []
    by = {i["id"]: i for i in res["items"]}
    assert by[first["id"]]["has_proposal_with_me"] is True and by[second["id"]]["has_proposal_with_me"] is False
    assert by[second["id"]]["approx_distance_km"] == 10  # charity profile pin 31.95/35.91 → ~10 km
    assert by[first["id"]]["donor"]["tags"][0]["code"] == "VERIFIED" and by[first["id"]]["donor"]["rating"] is None
    only = client.get("/api/v1/browse/offers?category=FRESH_PRODUCE", headers=charity[1]).json()
    assert [i["id"] for i in only["items"]] == [second["id"]]
    detail = client.get(f"/api/v1/browse/offers/{first['id']}", headers=charity[1]).json()
    assert detail["my_match_id"] == str(match_for(first["id"], r["id"]).id) and "pickup_address_text" not in detail["offer"]


def test_pfr_aidm_03_others_are_refused_and_unavailable_offers_hidden(client, donor, charity, admin, ai):
    o = offer(client, donor[1])
    assert code(client.get("/api/v1/browse/offers", headers=donor[1])) == "FORBIDDEN"
    assert client.get("/api/v1/browse/offers", headers=admin[1]).status_code == 403
    client.post(f"/api/v1/offers/{o['id']}/cancel", headers=donor[1], json={"reason": "x"})
    assert client.get("/api/v1/browse/offers", headers=charity[1]).json()["total"] == 0
    assert client.get(f"/api/v1/browse/offers/{o['id']}", headers=charity[1]).status_code == 404


# ---- settings (PFR-AIDM-04) ----------------------------------------------------------------------------------


def _settings_body(**over):  # noqa: ANN003, ANN202
    body = {"weights": {"suitability": 30, "quantity": 20, "location": 20, "availability": 15, "urgency": 15},
            "near_distance_km": 10, "max_distance_km": 50, "min_handoff_minutes": 30, "min_score": 50, "response_window_hours": 24,
            "expected_version": 1}
    body.update(over)
    return body


def test_pfr_aidm_04_invalid_sets_are_refused(client, admin):
    h = admin[1]
    put = lambda **o: client.put("/api/v1/admin/matching-settings", headers=h, json=_settings_body(**o))  # noqa: E731
    r = put(weights={"suitability": 40, "quantity": 20, "location": 20, "availability": 15, "urgency": 15})
    assert r.status_code == 400 and r.json()["error"]["fields"] == [{"field": "weights", "code": "WEIGHTS_TOTAL_INVALID"}]
    r = put(near_distance_km=50)
    assert r.json()["error"]["fields"] == [{"field": "near_distance_km", "code": "DISTANCE_ORDER_INVALID"}]
    r = put(min_score=0, response_window_hours=200, min_handoff_minutes=4)
    assert {f["field"] for f in r.json()["error"]["fields"]} == {"min_score", "response_window_hours", "min_handoff_minutes"}
    assert {f["code"] for f in r.json()["error"]["fields"]} == {"VALUE_OUT_OF_RANGE"}
    r = put(min_score="50")
    assert r.status_code == 400
    assert client.get("/api/v1/admin/matching-settings", headers=h).json()["settings"]["version"] == 1


def test_pfr_aidm_04_a_change_is_versioned_logged_per_field_and_audited(client, admin):
    h = admin[1]
    r = client.put("/api/v1/admin/matching-settings", headers=h, json=_settings_body(min_score=60, near_distance_km=5))
    assert r.status_code == 200 and r.json()["settings"]["version"] == 2 and r.json()["settings"]["min_score"] == 60
    with new_session() as s:
        logs = s.execute(select(MatchingSettingLog).order_by(MatchingSettingLog.field_name)).scalars().all()
        assert [(x.field_name, x.old_value, x.new_value, x.settings_version) for x in logs] == [
            ("min_score", 50, 60, 2), ("near_distance_km", 10, 5, 2)]
        assert s.execute(select(AdminActionLog.action)).scalars().all() == ["MATCHING_SETTINGS_CHANGED"]
    hist = client.get("/api/v1/admin/matching-settings/history", headers=h).json()
    assert hist["total"] == 1 and hist["items"][0]["actor_name"] == "Admin One" and hist["items"][0]["version_after"] == 2
    stale = client.put("/api/v1/admin/matching-settings", headers=h, json=_settings_body(min_score=70))
    assert (stale.status_code, code(stale), stale.json()["error"]["current_version"]) == (409, "SETTINGS_CHANGED", 2)
    same = client.put("/api/v1/admin/matching-settings", headers=h, json=_settings_body(min_score=60, near_distance_km=5, expected_version=2))
    assert same.json()["settings"]["version"] == 2  # no change → nothing written


def test_pfr_aidm_04_a_new_minimum_affects_only_new_proposals(client, admin, donor, charity, charity2, ai):
    o, _r, m = propose(client, donor, charity)
    client.put("/api/v1/admin/matching-settings", headers=admin[1], json=_settings_body(min_score=90))
    with new_session() as s:
        from app.modules.aidm.models import DonationMatch

        assert s.get(DonationMatch, m.id).status == "PENDING" and s.get(DonationMatch, m.id).min_score_used == 50
    request(client, charity2[1])
    queue(RunKind.OFFER, o["id"])
    run_all()
    assert client.get(f"/api/v1/offers/{o['id']}/matches", headers=donor[1]).json()["total"] == 1


def test_pfr_aidm_04_organizations_cannot_read_or_change_settings(client, donor):
    assert client.get("/api/v1/admin/matching-settings", headers=donor[1]).status_code == 403
    assert client.put("/api/v1/admin/matching-settings", headers=donor[1], json=_settings_body()).status_code == 403


# ---- administrators (PFR-AIDM-05) -------------------------------------------------------------------------------


def test_pfr_aidm_05_admin_list_filters_and_detail_with_ai_reason_and_addresses(client, admin, donor, charity, charity2, ai):
    o = offer(client, donor[1])
    r1, r2 = request(client, charity[1]), request(client, charity2[1])
    queue(RunKind.OFFER, o["id"])
    run_all()
    m1 = match_for(o["id"], r1["id"])
    client.post(f"/api/v1/matches/{m1.id}/reject", headers=charity[1], json={"reason": "No room"})
    h = admin[1]
    assert client.get("/api/v1/admin/matches", headers=h).json()["total"] == 2
    assert [i["id"] for i in client.get("/api/v1/admin/matches?status=REJECTED", headers=h).json()["items"]] == [str(m1.id)]
    assert client.get(f"/api/v1/admin/matches?account_id={charity2[0].id}", headers=h).json()["total"] == 1
    assert client.get(f"/api/v1/admin/matches?request_id={r2['id']}", headers=h).json()["total"] == 1
    assert client.get(f"/api/v1/admin/matches?offer_id={o['id']}", headers=h).json()["total"] == 2
    det = client.get(f"/api/v1/admin/matches/{m1.id}", headers=h).json()
    assert det["ai_reason"] == "Rice vs Rice" and det["suitability_source"] == "AI" and det["min_score_used"] == 50
    assert det["offer_pickup"]["address_text"] == "12 Rainbow St, Amman" and det["request_address"]["address_text"] == "University St 45, Amman"
    assert det["match"]["can_accept"] is False and det["match"]["counterparty_location"] is None
    assert det["best_overlap"] == {"date": d(1), "start_time": "10:00", "end_time": "12:00", "minutes": 120}
    assert [h["reason"] for h in det["match"]["status_history"] if h["event"] == "REJECTED"] == ["No room"]
    assert client.get(f"/api/v1/admin/matches/{uuid.uuid4()}", headers=h).status_code == 404


# ---- explanation (FR-AIDM-03, C5) --------------------------------------------------------------------------------


def test_fr_aidm_03_a_valid_ai_explanation_is_stored_in_both_languages(client, donor, charity, ai):
    ai.explanation = Explanation(source=ExplanationSource.AI, text_en="Same item, close by, part of the need.",
                                 text_ar="نفس الصنف، قريب، ويغطي جزءاً من الحاجة.")
    _o, _r, m = propose(client, donor, charity)
    body = client.get(f"/api/v1/matches/{m.id}", headers=donor[1]).json()["match"]["explanation"]
    assert (body["source"], body["text_en"]) == ("AI", "Same item, close by, part of the need.") and body["text_ar"].startswith("نفس الصنف")
    req = ai.explain_calls[0]
    assert set(req.components) == {"S", "Q", "L", "A", "U"} and req.flags == ("PARTIAL", "AI")  # nothing else is sent


def test_fr_aidm_03_an_invalid_explanation_falls_back_to_the_template(client, donor, charity, ai):
    ai.explanation = Explanation(source=ExplanationSource.AI, text_en="Call 0791234567", text_ar="نفس الصنف")
    _o, _r, m = propose(client, donor, charity)
    assert client.get(f"/api/v1/matches/{m.id}", headers=donor[1]).json()["match"]["explanation"]["source"] == "TEMPLATE"


def test_c5_explanation_text_checks():
    assert explain.valid_text("Close by and urgent.", "en")
    assert not explain.valid_text("x" * 301, "en")
    assert not explain.valid_text("Mail a@b.co", "en")
    assert not explain.valid_text("See www.example.org", "en")
    assert not explain.valid_text("Call 123", "en")
    assert not explain.valid_text("قريب", "en") and not explain.valid_text("Near", "ar")
    assert explain.valid_text("قريب وعاجل، 2 من 3 عوامل قوية.", "ar")
    assert not explain.valid_text("رقم ٠٧٩١", "ar")
