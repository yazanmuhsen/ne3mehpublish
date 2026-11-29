"""The worker: Drafts from a result (FR-AIDIE-02), validation (BR-AIDIE-06, AC-AIDIE-14), all or nothing
(AC-AIDIE-18), failures and Try again (FR-AIDIE-06, BR-AIDIE-03), late answers, stuck jobs, notifications."""

from __future__ import annotations

import uuid
from decimal import Decimal

from sqlalchemy import select

from app.core.ai.interface import AiFailure, ExtractResult
from app.core.auth.models import AccountStatus
from app.core.config import get_config
from app.core.db import new_session
from app.core.jobs.pollers import registered_pollers
from app.core.jobs.scheduler import registered_tasks
from app.modules.aidie import jobs, validation
from app.modules.aidie.models import AiExtraction, DraftFieldHint, DraftItem
from app.modules.dcm import transitions as dcm_T
from app.modules.dcm.models import Offer
from app.modules.na.models import Notification
from tests.aidie.conftest import DEMO, code, extracted, item, run_worker, submit
from tests.conftest import set_status


def _notes() -> list[tuple[uuid.UUID, str]]:
    with new_session() as s:
        return [(n.recipient_id, n.event_code) for n in s.execute(select(Notification).order_by(Notification.created_at)).scalars()]


def _extraction(extraction_id) -> AiExtraction:  # noqa: ANN001
    with new_session() as s:
        return s.get(AiExtraction, uuid.UUID(str(extraction_id)))


# ---- FR-AIDIE-02 Drafts -----------------------------------------------------------------------------------------


def test_fr_aidie_02_one_draft_per_item_in_order_in_one_go(client, donor, fake_ai):
    acc, h = donor
    detail = extracted(client, h)
    e = detail["extraction"]
    assert (e["status"], e["drafts_count"], e["more_items_found"]) == ("COMPLETED", 2, False)
    assert [(d["position"], d["item_name"], d["quantity"], d["unit"]) for d in detail["drafts"]] == [
        (1, "rice", "20.00", "KG"), (2, "milk", "3.00", "BOXES")]
    with new_session() as s:
        offers = s.execute(select(Offer).order_by(Offer.created_at)).scalars().all()
        hints = {(h.field, h.hint) for h in s.execute(select(DraftFieldHint).where(DraftFieldHint.offer_id == offers[1].id)).scalars()}
    assert {(o.status, o.origin, str(o.ai_source_id)) for o in offers} == {("DRAFT", "AI", e["id"])}
    # never availability, location, windows or handling from the AI
    assert all(o.availability_start is None and o.pickup_address_text is None and o.handling_refrigerated is None for o in offers)
    assert hints == {("item_name", "AI_FILLED"), ("quantity", "AI_FILLED"), ("unit", "AI_FILLED"), ("category", "AI_FILLED"),
                     ("expiry_date", "AI_FILLED"), ("notes", "NOT_STATED")}
    assert _notes() == [(acc.id, "DRAFTS_READY")]


def test_fr_aidie_02_at_most_ten_drafts_and_more_items_found(client, donor, fake_ai):
    _, h = donor
    fake_ai.answer = ExtractResult(items=tuple(item(f"item {i}", i + 1, "KG") for i in range(12)))
    detail = extracted(client, h, "twelve things")
    assert (detail["extraction"]["drafts_count"], detail["extraction"]["more_items_found"]) == (10, True)
    assert [d["item_name"] for d in detail["drafts"]][-1] == "item 9"


def test_fr_aidie_02_no_valid_item_is_no_items_found(client, donor, fake_ai):
    acc, h = donor
    fake_ai.answer = ExtractResult(items=(item("x", 1, "KG"), item(None, 3, "KG")))  # names under 2 characters are dropped
    detail = extracted(client, h, "thanks for your work")
    assert (detail["extraction"]["status"], detail["drafts"]) == ("NO_ITEMS", [])
    assert _notes() == [(acc.id, "EXTRACTION_NO_ITEMS")]


def test_ac_aidie_14_ambiguous_quantity_and_relative_expiry_stay_empty_with_hint_ambiguous(client, donor, fake_ai):
    _, h = donor
    fake_ai.answer = ExtractResult(items=(
        item("rice", 10, "KG", "PACKAGED_FOOD", expiry="tomorrow", ambiguous=("quantity",)),
    ))
    detail = extracted(client, h, "about 10 or 12 kg of rice, expires tomorrow")
    draft = client.get(f"/api/v1/drafts/{detail['drafts'][0]['id']}", headers=h).json()["draft"]
    assert (draft["quantity"], draft["expiry_date"]) == (None, None)
    assert (draft["field_hints"]["quantity"], draft["field_hints"]["expiry_date"]) == ("AMBIGUOUS", "AMBIGUOUS")
    assert draft["field_hints"]["item_name"] == "AI_FILLED"


def test_br_aidie_06_every_value_is_checked_and_nothing_is_guessed():
    v = validation.validate_item
    long_name = v(item("  " + "n" * 120 + "  ", 1, "KG"))
    assert long_name.item_name == "n" * 100  # trimmed and cut to 100
    assert v(item("chairs", Decimal("2.5"), "PIECES")).quantity is None  # never rounded
    assert v(item("rice", Decimal("2.555"), "KG")).quantity is None  # at most 2 decimals
    assert v(item("rice", Decimal("100001"), "KG")).quantity is None
    assert v(item("rice", Decimal("0"), "KG")).quantity is None
    assert v(item("rice", Decimal("2.5"), "KG")).quantity == Decimal("2.5")
    assert (v(item("rice", 1, "SACKS", "GRAINS")).unit, v(item("rice", 1, "SACKS", "GRAINS")).category) == (None, None)
    assert v(item("rice", 1, "SACKS")).hints["unit"] == "AMBIGUOUS"
    assert v(item("coats", 3, "PIECES", "CLOTHING", "2026-12-01")).expiry_date is None  # expiry only for food …
    from datetime import date

    assert v(item("thing", 3, "PIECES", None, "2026-12-01")).expiry_date == date(2026, 12, 1)  # … or an empty category
    assert v(item("milk", 3, "BOXES", "PACKAGED_FOOD", "12/01/2026")).expiry_date is None  # only full ISO dates
    assert v(item("milk", 3, "BOXES", "PACKAGED_FOOD", "2026-12")).expiry_date is None
    assert len(v(item("milk", 3, "BOXES", notes="n" * 600)).notes) == 500
    assert v(item("milk", 3, "BOXES", notes="cold", ambiguous=("notes",))).notes is None
    assert v(item("milk")).hints["quantity"] == "NOT_STATED"


def test_ac_aidie_18_third_draft_failing_leaves_no_draft_and_saved_failed(client, donor, fake_ai, monkeypatch):
    acc, h = donor
    fake_ai.answer = ExtractResult(items=(item("rice", 1, "KG"), item("milk", 2, "BOXES"), item("oil", 3, "LITRES")))
    real, calls = dcm_T.create_draft, []

    def failing(*args, **kwargs):  # noqa: ANN002, ANN003, ANN202
        calls.append(1)
        if len(calls) == 3:
            raise RuntimeError("disk full")
        return real(*args, **kwargs)

    monkeypatch.setattr(dcm_T, "create_draft", failing)
    r = submit(client, h, "three items")
    run_worker()
    e = _extraction(r.json()["extraction"]["id"])
    assert (e.status, e.failure_code) == ("FAILED", "SAVE_FAILED")
    with new_session() as s:
        assert s.execute(select(Offer)).first() is None and s.execute(select(DraftItem)).first() is None
        assert s.execute(select(DraftFieldHint)).first() is None
    assert _notes() == [(acc.id, "EXTRACTION_FAILED")]


# ---- FR-AIDIE-06 failures, Try again, discard -----------------------------------------------------------------


def test_fr_aidie_06_provider_failures_keep_the_description_and_create_nothing(client, donor, fake_ai):
    _, h = donor
    for failure in (AiFailure.AI_UNAVAILABLE, AiFailure.AI_RESPONSE_INVALID):
        fake_ai.answer = failure
        r = submit(client, h, f"text for {failure}")
        run_worker()
        e = _extraction(r.json()["extraction"]["id"])
        assert (e.status, e.failure_code, e.description_text) == ("FAILED", failure.value, f"text for {failure}")
    with new_session() as s:
        assert s.execute(select(Offer)).first() is None


def test_fr_aidie_06_time_limit_is_ai_timeout(client, donor, fake_ai, monkeypatch):
    _, h = donor
    monkeypatch.setattr(get_config(), "ai_extract_timeout_seconds", 0.2)
    fake_ai.sleep = 1.0
    r = submit(client, h)
    run_worker()
    assert _extraction(r.json()["extraction"]["id"]).failure_code == "AI_TIMEOUT"


def test_nfr_rel_05_without_the_ai_extraction_fails_cleanly(client, donor):
    _, h = donor  # the default stub provider: no AI at all
    r = submit(client, h)
    run_worker()
    assert _extraction(r.json()["extraction"]["id"]).failure_code == "AI_UNAVAILABLE"
    offer = client.post("/api/v1/offers", headers=h, json={  # the manual form still works
        "client_request_id": str(uuid.uuid4()), "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "5", "unit": "KG",
        "expiry_date": "2026-12-01", "availability_start": "2026-11-21", "availability_end": "2026-11-23",
        "pickup_address_text": "Amman", "pickup_latitude": 31.9, "pickup_longitude": 35.9,
        "collection_windows": [{"date": "2026-11-22", "start_time": "10:00", "end_time": "12:00"}]})
    assert offer.status_code == 201


def test_fr_aidie_06_try_again_only_when_failed_attempts_plus_one(client, donor, fake_ai):
    _, h = donor
    fake_ai.answer = AiFailure.AI_UNAVAILABLE
    r = submit(client, h)
    eid = r.json()["extraction"]["id"]
    assert code(client.post(f"/api/v1/ai-extractions/{eid}/retry", headers=h)) == "INVALID_STATUS"  # still PROCESSING
    run_worker()
    fake_ai.answer = jobs_demo_result()
    again = client.post(f"/api/v1/ai-extractions/{eid}/retry", headers=h)
    assert again.status_code == 202
    assert (again.json()["extraction"]["status"], again.json()["extraction"]["attempts"], again.json()["extraction"]["failure_code"]) == (
        "PROCESSING", 2, None)
    run_worker()
    assert _extraction(eid).status == "COMPLETED"
    retry_done = client.post(f"/api/v1/ai-extractions/{eid}/retry", headers=h)
    assert (code(retry_done), retry_done.json()["error"]["current_status"]) == ("INVALID_STATUS", "COMPLETED")


def jobs_demo_result() -> ExtractResult:
    from tests.aidie.conftest import DEMO_RESULT

    return DEMO_RESULT


def test_fr_aidie_06_a_late_answer_for_an_older_attempt_is_ignored(client, donor, fake_ai):
    _, h = donor
    r = submit(client, h)
    eid = uuid.UUID(r.json()["extraction"]["id"])
    first = jobs.claim_next()  # attempt 1 is in flight…
    assert jobs._fail(first, jobs.FailureCode.AI_TIMEOUT)  # …it is recorded as failed meanwhile, and the donor tries again
    assert client.post(f"/api/v1/ai-extractions/{eid}/retry", headers=h).status_code == 202
    assert jobs.record_result(first, jobs_demo_result()) is False  # attempt 1's answer arrives late: ignored
    with new_session() as s:
        assert s.execute(select(Offer)).first() is None
    run_worker()  # attempt 2
    assert (_extraction(eid).status, _extraction(eid).attempts) == ("COMPLETED", 2)


def test_br_aidie_03_discard_only_failed_or_no_items(client, donor, fake_ai):
    _, h = donor
    done = extracted(client, h)
    r = client.delete(f"/api/v1/ai-extractions/{done['extraction']['id']}", headers=h)
    assert (code(r), r.json()["error"]["current_status"]) == ("INVALID_STATUS", "COMPLETED")
    fake_ai.answer = ExtractResult(items=())
    empty = extracted(client, h, "nothing here")
    assert client.delete(f"/api/v1/ai-extractions/{empty['extraction']['id']}", headers=h).status_code == 204
    assert _extraction(empty["extraction"]["id"]) is None
    assert code(client.delete(f"/api/v1/ai-extractions/{uuid.uuid4()}", headers=h)) == "NOT_FOUND"


# ---- leases, stuck jobs, notifications, schedule ----------------------------------------------------------------


def test_pfr_aidie_01_a_lost_lease_is_reclaimed_until_the_stuck_limit(client, donor, fake_ai, fixed_clock):
    _, h = donor
    submit(client, h)
    first = jobs.claim_next()
    assert first is not None and jobs.claim_next() is None  # leased
    fixed_clock.advance(seconds=61)  # the worker died; the lease ran out, still under 2 min
    second = jobs.claim_next()
    assert second is not None and (second.extraction_id, second.attempt) == (first.extraction_id, first.attempt)


def test_pfr_aidie_01_stuck_processing_becomes_failed_interrupted(client, donor, fake_ai, fixed_clock):
    acc, h = donor
    r = submit(client, h)
    jobs.claim_next()
    fixed_clock.advance(minutes=3)
    assert jobs.claim_next() is None  # too old to claim
    assert jobs.fail_stuck() == 1
    assert jobs.fail_stuck() == 0
    e = _extraction(r.json()["extraction"]["id"])
    assert (e.status, e.failure_code) == ("FAILED", "INTERRUPTED")
    assert _notes() == [(acc.id, "EXTRACTION_FAILED")]


def test_pfr_aidie_01_a_restricted_owner_is_not_notified(client, donor, fake_ai):
    acc, h = donor
    submit(client, h)
    set_status(acc.id, AccountStatus.SUSPENDED)
    run_worker()
    assert _notes() == []
    with new_session() as s:
        assert s.execute(select(AiExtraction)).scalar_one().status == "COMPLETED"  # the extraction itself continues


def test_pfr_aidie_01_worker_and_stuck_check_are_registered():
    assert "aidie_extraction" in registered_pollers()
    task = registered_tasks()["aidie_stuck_extractions"]
    assert {f.name: str(f) for f in task.trigger.fields}["minute"] == "*"
    assert get_config().extraction_stuck_seconds > get_config().ai_extract_timeout_seconds  # limit > timeout (Timing)
    assert get_config().worker_poll_seconds <= 1.0  # NFR-PERF-03 needs a poll of at most 1 s


def test_fr_aidie_02_demo_text_reaches_the_ai_unchanged_apart_from_masking(client, donor, fake_ai):
    _, h = donor
    submit(client, h, DEMO)
    run_worker()
    assert fake_ai.requests[0].masked_text == DEMO
