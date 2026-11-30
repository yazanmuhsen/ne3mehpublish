"""Module 2.10: FR-ITR-01…06 (impact figures, overview, factors, reports). Clock: 2026-11-21 09:00 UTC."""

from __future__ import annotations

import uuid

from sqlalchemy import select

from app.core.audit import AdminActionLog
from app.core.db import new_session
from app.modules.itr import service
from tests.cnm.conftest import tick
from tests.dcc.conftest import code
from tests.itr.conftest import PERIOD, complete, donation


def _impact(client, h, **period):  # noqa: ANN001, ANN003, ANN201
    r = client.get("/api/v1/impact/me", headers=h, params=period or PERIOD)
    assert r.status_code == 200, r.text
    return r.json()["impact"]


def _factor(client, h, **body):  # noqa: ANN001, ANN003, ANN201
    base = {"name": "Factor", "unit": "kg/kg", "source": "Test source", "effective_date": "2026-11-01"}
    return client.post("/api/v1/admin/impact-factors", headers=h, json=base | body)


def _metric(impact, metric, category=None):  # noqa: ANN001, ANN201
    return next((e for e in impact["estimates"] if e["metric"] == metric and e["category"] == category), None)


# ---- organization figures (FR-ITR-01/02/06) ----------------------------------------------------------------------------


def test_fr_itr_01_02_06_totals_only_from_completed_with_the_received_quantity(client, donor, charity, admin, ai):
    done = donation(client, donor, charity)  # 20 kg rice
    complete(client, donor, charity, done, "18", note="2 kg short")
    donation(client, donor, charity, offer={"item_name": "Pasta"}, request={"item_name": "Pasta"})  # active: not counted
    failed = donation(client, donor, charity, offer={"item_name": "Sugar"}, request={"item_name": "Sugar"})
    client.post(f"/api/v1/donations/{failed}/confirmations", headers=charity[1], json={"answer": "DID_NOT_HAPPEN", "reason": "Nobody came."})
    client.post(f"/api/v1/admin/donations/{failed}/cancel", headers=admin[1], json={"reason": "No handoff."})
    for h in (donor[1], charity[1]):  # as donor and as receiver
        imp = _impact(client, h)
        assert (imp["donations_confirmed"], imp["donations_completed"], imp["donations_cancelled"]) == (3, 1, 1)
        assert imp["verified_totals"] == [{"unit": "KG", "category": "PACKAGED_FOOD", "quantity": "18.00", "label": "VERIFIED"}]
    assert _impact(client, donor[1], **{"from": "2026-12-01", "to": "2026-12-31"})["verified_totals"] == []


def test_fr_itr_01_different_units_are_never_summed(client, donor, charity, ai):
    a = donation(client, donor, charity)
    complete(client, donor, charity, a, "20")
    b = donation(client, donor, charity, offer={"item_name": "Milk", "quantity": "10", "unit": "BOXES"},
                 request={"item_name": "Milk", "quantity": "10", "unit": "BOXES"})
    complete(client, donor, charity, b, "9", note="One box damaged")
    totals = {(v["unit"], v["category"]): v["quantity"] for v in _impact(client, donor[1])["verified_totals"]}
    assert totals == {("KG", "PACKAGED_FOOD"): "20.00", ("BOXES", "PACKAGED_FOOD"): "9.00"}


def test_fr_itr_01_admin_completed_without_a_receipt_uses_the_offer_quantity(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    client.post(f"/api/v1/donations/{did}/confirmations", headers=charity[1], json={"answer": "DID_NOT_HAPPEN", "reason": "Not sure"})
    client.post(f"/api/v1/admin/donations/{did}/complete", headers=admin[1], json={"reason": "Confirmed by phone."})
    assert _impact(client, donor[1])["verified_totals"][0]["quantity"] == "20.00"


# ---- estimates (FR-ITR-05) ------------------------------------------------------------------------------------------------


def test_fr_itr_05_meals_from_the_seeded_kg_per_meal_with_formula_and_factor(client, donor, charity, ai):
    did = donation(client, donor, charity)
    complete(client, donor, charity, did, "18", note="short")
    meals = _metric(_impact(client, donor[1]), "MEALS")
    assert (meals["value"], meals["label"], meals["formula"]) == ("36.00", "ESTIMATED", "food kg ÷ kg per meal")
    assert [(f["kind"], f["value"], f["effective_date"]) for f in meals["factors"]] == [("KG_PER_MEAL", "0.5", "2000-01-01")]


def test_fr_itr_05_pieces_and_boxes_need_an_average_weight_litres_never_converted(client, donor, charity, admin, ai):
    boxes = donation(client, donor, charity, offer={"item_name": "Milk", "quantity": "10", "unit": "BOXES"},
                     request={"item_name": "Milk", "quantity": "10", "unit": "BOXES"})
    complete(client, donor, charity, boxes, "10")
    juice = donation(client, donor, charity, offer={"item_name": "Juice", "quantity": "5", "unit": "LITRES"},
                     request={"item_name": "Juice", "quantity": "5", "unit": "LITRES"})
    complete(client, donor, charity, juice, "5")
    assert _impact(client, donor[1])["estimates"] == []  # verified figures only (no average weight yet)
    assert _factor(client, admin[1], kind="AVG_KG_PER_BOX", category="PACKAGED_FOOD", value="1.5").status_code == 201
    imp = _impact(client, donor[1])
    est = _metric(imp, "ESTIMATED_KG", "PACKAGED_FOOD")
    assert est["value"] == "15.00" and est["factors"][0]["kind"] == "AVG_KG_PER_BOX"
    assert _metric(imp, "MEALS")["value"] == "30.00"  # 15 kg ÷ 0.5; the 5 litres are never converted
    assert {f["kind"] for f in _metric(imp, "MEALS")["factors"]} == {"KG_PER_MEAL", "AVG_KG_PER_BOX"}


def test_fr_itr_05_waste_and_co2_per_food_category_only_where_a_factor_exists(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    complete(client, donor, charity, did, "20")
    _factor(client, admin[1], kind="CO2_AVOIDED_PER_KG", category="PACKAGED_FOOD", value="2.5", unit="kg CO2/kg")
    imp = _impact(client, donor[1])
    assert _metric(imp, "CO2_AVOIDED", "PACKAGED_FOOD")["value"] == "50.00"
    assert _metric(imp, "FOOD_WASTE_AVOIDED", "PACKAGED_FOOD") is None


def test_fr_itr_05_the_factor_in_effect_on_the_completion_date_applies(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    complete(client, donor, charity, did, "20")  # completed 2026-11-21
    _factor(client, admin[1], kind="KG_PER_MEAL", value="0.4", effective_date="2026-11-22")  # later version: not for this one
    assert _metric(_impact(client, donor[1]), "MEALS")["value"] == "40.00"
    _factor(client, admin[1], kind="KG_PER_MEAL", value="0.25", effective_date="2026-11-21")
    assert _metric(_impact(client, donor[1]), "MEALS")["value"] == "80.00"


# ---- factors (FR-ITR-05, C5) --------------------------------------------------------------------------------------------------


def test_fr_itr_05_factor_management_is_admin_only_validated_versioned_and_audited(client, donor, admin):
    assert _factor(client, donor[1], kind="KG_PER_MEAL", value="0.4").status_code == 403
    r = _factor(client, admin[1], kind="CO2_AVOIDED_PER_KG", value="2", category="CLOTHING")
    assert r.json()["error"]["fields"] == [{"field": "category", "code": "VALUE_OUT_OF_RANGE"}]
    r = _factor(client, admin[1], kind="AVG_KG_PER_PIECE", value="0")
    assert {(f["field"], f["code"]) for f in r.json()["error"]["fields"]} == {("category", "FIELD_REQUIRED"), ("value", "VALUE_OUT_OF_RANGE")}
    assert _factor(client, admin[1], kind="KG_PER_MEAL", value="0.4", category="COOKED_FOOD").json()["error"]["fields"] == [
        {"field": "category", "code": "VALUE_OUT_OF_RANGE"}]
    assert _factor(client, admin[1], kind="AVG_KG_PER_PIECE", value="0.2", category="CLOTHING").status_code == 201
    dup = _factor(client, admin[1], kind="AVG_KG_PER_PIECE", value="0.3", category="CLOTHING")
    assert (dup.status_code, code(dup)) == (409, "ALREADY_EXISTS")
    items = client.get("/api/v1/admin/impact-factors", headers=admin[1]).json()["items"]
    assert {(i["kind"], i["category"]) for i in items} == {("KG_PER_MEAL", None), ("AVG_KG_PER_PIECE", "CLOTHING")}
    with new_session() as s:
        assert s.execute(select(AdminActionLog.action)).scalars().all() == ["IMPACT_FACTOR_ADDED"]


# ---- administrator overview (FR-ITR-03) ---------------------------------------------------------------------------------------


def test_fr_itr_03_overview_accounts_offers_requests_and_completion_rate(client, donor, charity, charity2, admin, ai):
    done = donation(client, donor, charity)
    complete(client, donor, charity, done, "20")
    donation(client, donor, charity2, offer={"item_name": "Pasta"}, request={"item_name": "Pasta"})
    r = client.get("/api/v1/admin/impact/overview", headers=admin[1], params=PERIOD)
    o = r.json()["overview"]
    assert (o["donations_confirmed"], o["donations_completed"], o["completion_rate"]) == (2, 1, 0.5)
    accounts = {(a["org_type"], a["status"]): a["count"] for a in o["accounts_by_type_and_status"]}
    assert accounts[("DONATOR", "APPROVED")] == 1 and accounts[("RECEIVER", "APPROVED")] == 2
    assert o["available_offers"] == 0 and o["active_requests"] == 2  # both requests: one Matched, one Open with 10 kg left
    assert o["verified_totals"][0]["quantity"] == "20.00"
    empty = client.get("/api/v1/admin/impact/overview", headers=admin[1], params={"from": "2026-01-01", "to": "2026-01-31"}).json()["overview"]
    assert empty["completion_rate"] is None
    assert client.get("/api/v1/admin/impact/overview", headers=donor[1], params=PERIOD).status_code == 403


def test_fr_itr_02_period_validation(client, donor):
    r = client.get("/api/v1/impact/me", headers=donor[1], params={"from": "2026-11-30", "to": "2026-11-01"})
    assert r.json()["error"]["fields"] == [{"field": "to", "code": "VALUE_OUT_OF_RANGE"}]
    r = client.get("/api/v1/impact/me", headers=donor[1], params={"from": "2026-11-01"})
    assert r.json()["error"]["fields"] == [{"field": "to", "code": "FIELD_REQUIRED"}]


# ---- reports (FR-ITR-04, D-32, D-33) -------------------------------------------------------------------------------------------


def _report(client, h, **body):  # noqa: ANN001, ANN003, ANN201
    return client.post("/api/v1/impact-reports", headers=h, json={"client_request_id": str(uuid.uuid4()), "format": "PDF"} | PERIOD | body)


def _run_worker() -> None:
    while (rid := service.claim_report()) is not None:
        service.generate(rid)


def test_fr_itr_04_a_pdf_report_in_arabic_stores_its_figures_and_reopens_unchanged(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    complete(client, donor, charity, did, "18", note="short")
    r = _report(client, donor[1])  # the donor's language is Arabic
    assert r.status_code == 202 and r.json()["report"]["status"] == "PENDING"
    rid = r.json()["report"]["id"]
    early = client.get(f"/api/v1/impact-reports/{rid}/file", headers=donor[1])
    assert (early.status_code, code(early)) == (409, "INVALID_STATUS")
    _run_worker()
    rep = client.get(f"/api/v1/impact-reports/{rid}", headers=donor[1]).json()["report"]
    assert (rep["status"], rep["language"], rep["file_url"]) == ("READY", "AR", f"/api/v1/impact-reports/{rid}/file")
    assert rep["figures"]["verified_totals"][0]["quantity"] == "18.00" and rep["factors_used"][0]["kind"] == "KG_PER_MEAL"
    f = client.get(rep["file_url"], headers=donor[1])
    assert f.headers["content-type"] == "application/pdf" and f.content.startswith(b"%PDF-")
    assert "attachment" in f.headers["content-disposition"]
    _factor(client, admin[1], kind="KG_PER_MEAL", value="0.25", effective_date="2026-11-01")  # a new version later
    again = client.get(f"/api/v1/impact-reports/{rid}", headers=donor[1]).json()["report"]
    assert again["figures"] == rep["figures"] and again["factors_used"] == rep["factors_used"]  # snapshot (D-33)
    assert client.get(f"/api/v1/impact-reports/{rid}", headers=charity[1]).status_code == 404
    assert client.get(f"/api/v1/impact-reports/{rid}/file", headers=charity[1]).status_code == 404
    assert [x["id"] for x in client.get("/api/v1/impact-reports", headers=donor[1]).json()["items"]] == [rid]


def test_fr_itr_04_csv_report_utf8_with_bom_and_platform_scope_for_administrators(client, donor, charity, admin, ai):
    did = donation(client, donor, charity)
    complete(client, donor, charity, did, "20")
    crid = str(uuid.uuid4())
    first = _report(client, charity[1], format="CSV", client_request_id=crid)
    repeat = _report(client, charity[1], format="CSV", client_request_id=crid)
    assert (first.status_code, repeat.status_code) == (202, 200) and first.json()["report"]["id"] == repeat.json()["report"]["id"]
    assert code(_report(client, charity[1], scope="PLATFORM")) == "FORBIDDEN"
    assert _report(client, admin[1], scope="ORGANIZATION").json()["error"]["fields"] == [{"field": "scope", "code": "VALUE_OUT_OF_RANGE"}]
    platform = _report(client, admin[1], scope="PLATFORM", format="CSV")
    _run_worker()
    csv_bytes = client.get(f"/api/v1/impact-reports/{first.json()['report']['id']}/file", headers=charity[1]).content
    assert csv_bytes.startswith("﻿".encode()) and "المجاميع المؤكدة".encode() in csv_bytes  # the charity reads Arabic
    pid = platform.json()["report"]["id"]
    rep = client.get(f"/api/v1/impact-reports/{pid}", headers=admin[1]).json()["report"]
    assert rep["status"] == "READY" and rep["figures"]["completion_rate"] == 1.0


def test_fr_itr_04_a_failing_report_is_retried_then_failed(client, donor, ai, monkeypatch):
    from app.modules.itr import render

    rid = _report(client, donor[1]).json()["report"]["id"]
    monkeypatch.setattr(render, "render_pdf", lambda *a: (_ for _ in ()).throw(RuntimeError("font missing")))
    for _ in range(3):
        _run_worker()
        tick()
    assert client.get(f"/api/v1/impact-reports/{rid}", headers=donor[1]).json()["report"]["status"] == "FAILED"
