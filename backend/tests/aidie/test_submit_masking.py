"""Submit (FR-AIDIE-01, GR-08, GR-02), masking (BR-AIDIE-04, AC-AIDIE-05) and what is sent (NFR-PRIV-04)."""

from __future__ import annotations

import dataclasses
import uuid

from sqlalchemy import select

from app.core.ai.interface import ExtractRequest
from app.core.auth.models import AccountStatus, Category as OrgCategory, Role
from app.core.db import new_session
from app.modules.aidie.masking import EMAIL_MASK, PHONE_MASK, mask
from app.modules.aidie.models import AiExtraction
from tests.aidie.conftest import code, fields, run_worker, submit
from tests.conftest import login, make_account, set_status


def test_fr_aidie_01_accepted_at_once_as_processing_and_stored_verbatim(client, donor):
    acc, h = donor
    text = "  عندنا 20 kg rice و 3 علب milk  "
    r = submit(client, h, text)
    assert r.status_code == 202, r.text
    e = r.json()["extraction"]
    assert (e["status"], e["attempts"], e["failure_code"], e["more_items_found"]) == ("PROCESSING", 1, None, False)
    with new_session() as s:
        stored = s.execute(select(AiExtraction)).scalar_one()
    assert stored.description_text == text  # not trimmed, not translated
    assert client.get(f"/api/v1/ai-extractions/{e['id']}", headers=h).json()["description_text"] == text


def test_gr_08_repeated_client_request_id_returns_the_stored_extraction(client, donor):
    _, h = donor
    crid = str(uuid.uuid4())
    first = submit(client, h, "20 kg rice", crid)
    again = submit(client, h, "something else", crid)
    assert (first.status_code, again.status_code) == (202, 200)
    assert again.json()["extraction"]["id"] == first.json()["extraction"]["id"]
    with new_session() as s:
        assert len(s.execute(select(AiExtraction)).scalars().all()) == 1


def test_fr_aidie_01_description_required_and_too_long(client, donor):
    _, h = donor
    assert fields(submit(client, h, "")) == {("description", "DESCRIPTION_REQUIRED")}
    assert fields(submit(client, h, "   \n ")) == {("description", "DESCRIPTION_REQUIRED")}
    no_text = client.post("/api/v1/ai-extractions", headers=h, json={"client_request_id": str(uuid.uuid4())})
    assert fields(no_text) == {("description", "DESCRIPTION_REQUIRED")}
    assert fields(submit(client, h, "x" * 1001)) == {("description", "DESCRIPTION_TOO_LONG")}
    assert submit(client, h, "x" * 1000).status_code == 202


def test_pfr_aidie_01_only_approved_donators_administrators_have_no_access(client, donor):
    acc, h = donor
    receiver = login(client, make_account(category=OrgCategory.CHARITY))
    admin = login(client, make_account(role=Role.ADMIN))
    for headers in (receiver, admin):
        assert code(submit(client, headers)) == "FORBIDDEN"
        assert code(client.get("/api/v1/drafts", headers=headers)) == "FORBIDDEN"
        assert code(client.get("/api/v1/ai-extractions", headers=headers)) == "FORBIDDEN"
    set_status(acc.id, AccountStatus.SUSPENDED)
    assert submit(client, h).status_code == 403


def test_ac_aidie_05_contacts_are_masked_dates_and_quantities_kept(client, donor, fake_ai):
    _, h = donor
    text = "Email a@b.com or call 0791234567 / +962 79 123 4567. We have 100000 kg, best before 2026-11-10."
    submit(client, h, text)
    run_worker()
    sent = fake_ai.requests[0].masked_text
    for contact in ("a@b.com", "0791234567", "+962 79 123 4567", "79 123"):
        assert contact not in sent
    assert "100000 kg" in sent and "2026-11-10" in sent
    with new_session() as s:
        assert s.execute(select(AiExtraction)).scalar_one().description_text == text  # the stored text is never altered


def test_br_aidie_04_masking_rules():
    assert mask("x a.b+c@mail.co.uk y") == f"x {EMAIL_MASK} y"
    assert mask("call 1234567") == f"call {PHONE_MASK}"  # 7 digits
    assert mask("+9627912345") == PHONE_MASK
    assert mask("call 123456 now") == "call 123456 now"  # 6 digits: kept
    assert mask("(06) 555-1234") == PHONE_MASK  # 9 digits in groups
    assert mask("079-123-4567") == PHONE_MASK
    assert mask("12 345 678") == "12 345 678"  # 8 digits in groups: kept
    assert mask("اتصل ٠٧٩١٢٣٤٥٦٧") == f"اتصل {PHONE_MASK}"  # Eastern Arabic digits
    assert mask("۰۷۹ ۱۲۳ ۴۵۶۷") == PHONE_MASK
    assert mask("expiring 2026-12-01 20 kg rice") == "expiring 2026-12-01 20 kg rice"  # a date next to a quantity stays
    assert mask("3 boxes 12 kg") == "3 boxes 12 kg"


def test_nfr_priv_04_only_instruction_codes_and_masked_text_are_sent(client, donor, fake_ai):
    _, h = donor
    submit(client, h, "20 kg rice, Jasmine Restaurant, Rainbow St")
    run_worker()
    req = fake_ai.requests[0]
    assert [f.name for f in dataclasses.fields(ExtractRequest)] == ["masked_text", "category_codes", "unit_codes", "instruction"]
    assert req.category_codes == ("COOKED_FOOD", "PACKAGED_FOOD", "FRESH_PRODUCE", "CLOTHING", "CLEANING_SUPPLIES", "FURNITURE",
                                  "SCHOOL_SUPPLIES", "HYGIENE_PRODUCTS", "OTHER")
    assert req.unit_codes == ("KG", "PIECES", "BOXES", "LITRES")
    assert "never" in req.instruction.lower() and "{" not in req.instruction  # a fixed text, nothing filled in
    # nothing about the account goes along: only the donor's own words, masked
    assert req.masked_text == "20 kg rice, Jasmine Restaurant, Rainbow St"
