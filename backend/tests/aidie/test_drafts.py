"""Drafts: lists (PFR-AIDIE-01), review (FR-AIDIE-03/04), save (FR-AIDIE-06), confirm (FR-AIDIE-03, FR-DCM-05),
delete and retention (FR-AIDIE-05), nothing AI-made visible before confirmation (NFR-AIQ-02)."""

from __future__ import annotations

import uuid
from datetime import date

from sqlalchemy import select

from app.core.auth.models import Category as OrgCategory, Role
from app.core.db import new_session
from app.modules.aidie.models import AiExtraction, DraftFieldHint, DraftItem
from app.modules.dcm import rules as offer_rules, stubs as offer_stubs
from app.modules.dcm.models import Offer, OfferStatusLog
from tests.aidie.conftest import code, extracted, fields
from tests.conftest import login, make_account

COMPLETE = {  # what the donor fills before confirming (2.2 creation rules)
    "availability_start": "2026-11-21", "availability_end": "2026-11-23", "pickup_address_text": "12 Rainbow St, Amman",
    "pickup_latitude": 31.95, "pickup_longitude": 35.92, "collection_windows": [{"date": "2026-11-22", "start_time": "10:00", "end_time": "12:00"}],
}


def _draft(client, h, draft_id):  # noqa: ANN001, ANN202
    return client.get(f"/api/v1/drafts/{draft_id}", headers=h).json()["draft"]


# ---- lists ------------------------------------------------------------------------------------------------------


def test_pfr_aidie_01_my_drafts_and_needs_attention(client, donor, fake_ai, fixed_clock):
    _, h = donor
    older = extracted(client, h)
    fixed_clock.advance(minutes=1)
    newer = extracted(client, h)
    items = client.get("/api/v1/drafts", headers=h).json()
    assert items["total"] == 4 and items["page_size"] == 20
    assert [(i["ai_source_id"], i["position"]) for i in items["items"]] == [
        (newer["extraction"]["id"], 1), (newer["extraction"]["id"], 2), (older["extraction"]["id"], 1), (older["extraction"]["id"], 2)]
    assert all(i["incomplete"] for i in items["items"])  # dates, pickup and windows still missing
    assert client.get("/api/v1/ai-extractions", headers=h).json()["total"] == 0  # COMPLETED needs no attention
    fake_ai.answer = __import__("app.core.ai.interface", fromlist=["AiFailure"]).AiFailure.AI_TIMEOUT
    failed = extracted(client, h, "x" * 150)
    attention = client.get("/api/v1/ai-extractions?status=FAILED", headers=h).json()["items"]
    assert [(a["id"], a["failure_code"], len(a["description_preview"])) for a in attention] == [(failed["extraction"]["id"], "AI_TIMEOUT", 100)]
    assert client.get("/api/v1/ai-extractions?status=COMPLETED", headers=h).status_code == 400


def test_pfr_aidie_01_owner_only(client, donor, fake_ai):
    _, h = donor
    detail = extracted(client, h)
    draft_id, eid = detail["drafts"][0]["id"], detail["extraction"]["id"]
    other = login(client, make_account(category=OrgCategory.BUSINESS))
    for path in (f"/api/v1/drafts/{draft_id}", f"/api/v1/ai-extractions/{eid}"):
        assert code(client.get(path, headers=other)) == "NOT_FOUND"
    assert code(client.patch(f"/api/v1/drafts/{draft_id}", headers=other, json={"expected_version": 1, "notes": "x"})) == "NOT_FOUND"
    assert code(client.delete(f"/api/v1/drafts/{draft_id}", headers=other)) == "NOT_FOUND"
    admin = login(client, make_account(role=Role.ADMIN))
    assert code(client.get(f"/api/v1/ai-extractions/{eid}", headers=admin)) == "FORBIDDEN"


# ---- review and save ----------------------------------------------------------------------------------------------


def test_fr_aidie_03_04_draft_with_description_and_hints(client, donor, fake_ai):
    _, h = donor
    detail = extracted(client, h)
    body = client.get(f"/api/v1/drafts/{detail['drafts'][0]['id']}", headers=h).json()
    assert body["description_text"] == "20 kg rice and 3 boxes of milk expiring 2026-12-01"
    assert body["more_items_found"] is False
    d = body["draft"]
    assert (d["status"], d["origin"], d["version"], d["position"], d["ai_source_id"]) == ("DRAFT", "AI", 1, 1, detail["extraction"]["id"])
    assert d["field_hints"]["expiry_date"] == "NOT_STATED"  # rice: no expiry stated → the app asks the fixed question


def test_fr_aidie_06_save_is_format_checks_only_and_changed_fields_lose_their_hint(client, donor, fake_ai):
    _, h = donor
    draft_id = extracted(client, h)["drafts"][0]["id"]
    bad = client.patch(f"/api/v1/drafts/{draft_id}", headers=h, json={"expected_version": 1, "item_name": "r", "unit": "PIECES", "quantity": "2.5"})
    assert fields(bad) == {("item_name", "LENGTH_INVALID"), ("quantity", "INVALID_FORMAT")}
    ok = client.patch(f"/api/v1/drafts/{draft_id}", headers=h, json={"expected_version": 1, "quantity": "18"})
    assert ok.status_code == 200, ok.text
    d = ok.json()["draft"]
    assert (d["version"], d["quantity"], "quantity" in d["field_hints"], d["field_hints"]["item_name"]) == (2, "18.00", False, "AI_FILLED")
    assert d["availability_start"] is None  # saved incomplete: the full rules wait for confirmation
    stale = client.patch(f"/api/v1/drafts/{draft_id}", headers=h, json={"expected_version": 1, "notes": "x"})
    assert (code(stale), stale.json()["error"]["current_version"]) == ("OFFER_CHANGED", 2)
    same = client.patch(f"/api/v1/drafts/{draft_id}", headers=h, json={"expected_version": 2, "quantity": "18.00"})
    assert same.json()["draft"]["version"] == 2  # GR-08: a no-op changes nothing


def test_fr_aidie_06_save_refuses_an_availability_end_before_its_start_as_a_field_error(client, donor, fake_ai):
    """Found by the integration live check: the pair used to reach the table's CHECK and answer SERVER_ERROR."""
    _, h = donor
    draft_id = extracted(client, h)["drafts"][0]["id"]
    bad = client.patch(f"/api/v1/drafts/{draft_id}", headers=h,
                       json={"expected_version": 1, "availability_start": "2026-11-25", "availability_end": "2026-11-22"})
    assert bad.status_code == 400 and fields(bad) == {("availability_end", "VALUE_OUT_OF_RANGE")}
    same_day = client.patch(f"/api/v1/drafts/{draft_id}", headers=h,
                            json={"expected_version": 1, "availability_start": "2026-11-25", "availability_end": "2026-11-25"})
    assert same_day.status_code == 200 and same_day.json()["draft"]["version"] == 2  # Q-20: the same day is allowed
    past = client.patch(f"/api/v1/drafts/{draft_id}", headers=h,
                        json={"expected_version": 2, "availability_start": "2026-01-01", "availability_end": "2026-01-02"})
    assert past.status_code == 200  # dates in the past are a confirmation rule, not a format


# ---- confirm ----------------------------------------------------------------------------------------------------


def test_fr_aidie_03_confirm_applies_the_2_2_rules_and_keeps_the_id(client, donor, fake_ai, monkeypatch):
    acc, h = donor
    queued = []
    monkeypatch.setattr(offer_stubs, "request_matching_for_offer", lambda session, offer_id: queued.append(offer_id))
    detail = extracted(client, h)
    rice, milk = (d["id"] for d in detail["drafts"])
    r = client.post(f"/api/v1/drafts/{milk}/confirm", headers=h, json={"expected_version": 1, **COMPLETE})
    assert r.status_code == 200, r.text
    offer = r.json()["offer"]
    assert (offer["id"], offer["status"], offer["origin"], offer["quantity"], offer["expiry_date"], offer["ai_source_id"]) == (
        milk, "AVAILABLE", "AI", "3.00", "2026-12-01", detail["extraction"]["id"])
    assert queued == [uuid.UUID(milk)]  # TR2 after commit
    with new_session() as s:
        log = s.execute(select(OfferStatusLog).where(OfferStatusLog.offer_id == uuid.UUID(milk))).scalar_one()
        assert s.execute(select(DraftFieldHint).where(DraftFieldHint.offer_id == uuid.UUID(milk))).first() is None
        assert s.execute(select(DraftItem).where(DraftItem.offer_id == uuid.UUID(milk))).first() is None
    assert (log.from_status, log.to_status, log.event, log.actor_id) == ("DRAFT", "AVAILABLE", "CONFIRMED_FROM_DRAFT", acc.id)
    assert _draft(client, h, rice)["status"] == "DRAFT"  # each Draft is confirmed on its own
    assert code(client.get(f"/api/v1/drafts/{milk}", headers=h)) == "NOT_FOUND"  # an offer now, not a Draft
    after = client.get(f"/api/v1/ai-extractions/{detail['extraction']['id']}", headers=h).json()
    assert [d["id"] for d in after["drafts"]] == [rice]
    assert after["offers"] == [{"id": milk, "item_name": "milk", "status": "AVAILABLE"}]
    assert milk in [o["id"] for o in client.get("/api/v1/offers/mine", headers=h).json()["items"]]


def test_fr_aidie_03_confirm_errors_leave_the_draft_unchanged(client, donor, fake_ai):
    _, h = donor
    draft_id = extracted(client, h)["drafts"][0]["id"]
    r = client.post(f"/api/v1/drafts/{draft_id}/confirm", headers=h, json={"expected_version": 1, "quantity": "25"})
    assert code(r) == "VALIDATION_ERROR"
    assert {("availability_start", "FIELD_REQUIRED"), ("expiry_date", "FIELD_REQUIRED"), ("collection_windows", "FIELD_REQUIRED")} <= fields(r)
    d = _draft(client, h, draft_id)
    assert (d["status"], d["version"], d["quantity"]) == ("DRAFT", 1, "20.00")  # not even the new quantity was kept
    stale = client.post(f"/api/v1/drafts/{draft_id}/confirm", headers=h, json={"expected_version": 9, **COMPLETE, "expiry_date": "2026-12-05"})
    assert code(stale) == "OFFER_CHANGED"


# ---- delete and retention -----------------------------------------------------------------------------------------


def test_fr_aidie_05_description_goes_with_the_last_draft_only_when_no_offer_exists(client, donor, fake_ai):
    _, h = donor
    first = extracted(client, h)
    a, b = (d["id"] for d in first["drafts"])
    assert client.delete(f"/api/v1/drafts/{a}", headers=h).json() == {"deleted": True, "description_deleted": False}
    assert client.delete(f"/api/v1/drafts/{b}", headers=h).json() == {"deleted": True, "description_deleted": True}
    with new_session() as s:
        assert s.get(AiExtraction, uuid.UUID(first["extraction"]["id"])) is None

    second = extracted(client, h)
    rice, milk = (d["id"] for d in second["drafts"])
    client.post(f"/api/v1/drafts/{milk}/confirm", headers=h, json={"expected_version": 1, **COMPLETE})
    assert client.delete(f"/api/v1/drafts/{rice}", headers=h).json() == {"deleted": True, "description_deleted": False}
    kept = client.get(f"/api/v1/ai-extractions/{second['extraction']['id']}", headers=h).json()
    assert kept["description_text"] and kept["drafts"] == [] and kept["offers"][0]["id"] == milk  # linked to the offer


def test_pfr_aidie_01_drafts_never_expire(client, donor, fake_ai, fixed_clock):
    acc, h = donor
    draft_id = extracted(client, h)["drafts"][0]["id"]
    fixed_clock.advance(days=400)
    h = login(client, acc)
    assert _draft(client, h, draft_id)["status"] == "DRAFT"


# ---- NFR-AIQ-02: nothing AI-made acts before confirmation -------------------------------------------------------


def test_nfr_aiq_02_drafts_are_not_listed_shown_or_matchable(client, donor, fake_ai):
    acc, h = donor
    draft_id = extracted(client, h)["drafts"][0]["id"]
    assert client.get("/api/v1/offers/mine", headers=h).json()["total"] == 0
    admin = login(client, make_account(role=Role.ADMIN))
    assert code(client.get(f"/api/v1/offers/{draft_id}", headers=admin)) == "NOT_FOUND"
    with new_session() as s:
        draft = s.get(Offer, uuid.UUID(draft_id))
        owner = s.get(__import__("app.core.auth.models", fromlist=["Account"]).Account, acc.id)
        assert not offer_rules.is_matchable(draft, owner, date(2026, 11, 21))
        assert s.execute(select(Offer.id).where(offer_rules.active_offer_clause(date(2026, 11, 21)))).first() is None
