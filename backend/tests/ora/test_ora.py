"""Module 2.14: FR-ORA-01…09 (ranking, top contributors, placements, suggestions). Clock: 2026-11-21 09:00 UTC (Amman 12:00)."""

from __future__ import annotations

import threading
import uuid
from datetime import date, timedelta

from sqlalchemy import select, text

from app.core.audit import AdminActionLog
from app.core.auth.models import AccountStatus
from app.core.auth.models import Category as OrgCategory
from app.core.db import get_engine, new_session
from app.core.errors import AppError
from app.modules.ora import service
from app.modules.ora.models import Placement
from tests.cnm.conftest import tick
from tests.conftest import login, make_account, set_status
from tests.dcc.conftest import code
from tests.ora.conftest import completed, set_settings
from tests.orr.conftest import CLOTHING, by_charity, review

TODAY = date(2026, 11, 21)


def _top(client, h, **params):  # noqa: ANN001, ANN003, ANN201
    r = client.get("/api/v1/recognition/top-contributors", headers=h, params={"period": "MONTH"} | params)
    assert r.status_code == 200, r.text
    return r.json()


def _place(client, h, org_id, label="FEATURED", start=0, days=6):  # noqa: ANN001, ANN201
    body = {"organization_id": str(org_id), "label": label, "start_date": (TODAY + timedelta(days=start)).isoformat(),
            "end_date": (TODAY + timedelta(days=start + days)).isoformat()}
    r = client.post("/api/v1/admin/placements", headers=h, json=body)
    tick()
    return r


def _active(client, h):  # noqa: ANN001, ANN201
    r = client.get("/api/v1/placements/active", headers=h)
    assert r.status_code == 200, r.text
    return r.json()["placements"]


def _factor(kind: str, category: str, value: str) -> None:
    with get_engine().begin() as conn:
        conn.execute(text("INSERT INTO impact_factor (id, kind, name, value, unit, category, source, effective_date, created_at) "
                          "VALUES (gen_random_uuid(), :k, 'Average weight', :v, 'kg', :c, 'Test', DATE '2026-01-01', now())"),
                     {"k": kind, "v": value, "c": category})


# ---- figures and ranking (FR-ORA-01/02/08) ------------------------------------------------------------------------------


def test_fr_ora_01_figures_per_donator_totals_estimated_kg_litres_excluded_distinct_charities(client, donor, charity, charity2, ai):
    _factor("AVG_KG_PER_PIECE", "CLOTHING", "0.5")
    completed(client, donor, charity, received="18", note="2 kg short")  # 18 kg rice
    completed(client, donor, charity2, received="10", **CLOTHING)  # 10 pieces × 0.5 kg
    milk = {"offer": {"item_name": "Milk", "category": "PACKAGED_FOOD", "quantity": "12", "unit": "LITRES"},
            "request": {"item_name": "Milk", "category": "PACKAGED_FOOD", "quantity": "12", "unit": "LITRES"}}
    completed(client, donor, charity, received="12", **milk)  # litres: never converted
    e = _top(client, charity[1])["entries"][0]
    assert (e["completed_donations"], e["estimated_kg"], e["distinct_charities"]) == (3, 23.0, 2)
    totals = {(t["unit"], t["category"]): t["quantity"] for t in e["totals_per_unit"]}
    assert totals == {("KG", "PACKAGED_FOOD"): 18.0, ("PIECES", "CLOTHING"): 10.0, ("LITRES", "PACKAGED_FOOD"): 12.0}
    assert {t["label"] for t in e["totals_per_unit"]} == {"VERIFIED"}
    assert e["organization"]["id"] == str(donor[0].id) and e["organization"]["org_type"] == "DONATOR"


def test_fr_ora_08_score_is_the_weighted_sum_of_the_four_criteria(client, donor, donor2, charity, ai):
    completed(client, donor, charity)
    completed(client, donor, charity)  # A: 2 completed, 40 kg, no rating
    b = completed(client, donor2, charity)  # B: 1 completed, 20 kg, rating 5
    review(client, charity[1], b, by_charity(overall_rating=5))
    data = _top(client, charity[1])
    assert (data["from"], data["to"]) == ("2026-11-01", "2026-11-21")  # the month, capped at today (C1)
    a_entry, b_entry = data["entries"]
    # weeks in period = 3 (7-day weeks from 1 Nov); both completed in the third → consistency 1/3
    assert (a_entry["organization"]["id"], a_entry["score"], a_entry["consistency"], a_entry["average_rating"]) == (
        str(donor[0].id), 66.67, 0.3333, None)  # 30·2/2 + 30·40/40 + 20/3 + 0
    assert (b_entry["rank"], b_entry["score"], b_entry["average_rating"]) == (2, 56.67, 5.0)  # 30·1/2 + 30·20/40 + 20/3 + 20·5/5
    set_settings(ranking_weight_completed=10, ranking_weight_kg=10, ranking_weight_consistency=20, ranking_weight_rating=60)
    assert _top(client, charity[1])["entries"][0]["organization"]["id"] == str(donor2[0].id)  # administrator-set weights


def test_fr_ora_08_ties_more_completed_then_earlier_registration(client, donor, donor2, charity, ai):
    completed(client, donor2, charity)
    completed(client, donor, charity)
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE account SET created_at = :t WHERE id = :id"), {"t": "2025-01-01T00:00:00Z", "id": donor2[0].id})
        conn.execute(text("UPDATE account SET created_at = :t WHERE id = :id"), {"t": "2025-06-01T00:00:00Z", "id": donor[0].id})
    entries = _top(client, charity[1])["entries"]
    assert entries[0]["score"] == entries[1]["score"]
    assert [e["organization"]["id"] for e in entries] == [str(donor2[0].id), str(donor[0].id)]  # earlier registration first
    # Equal score, different counts: only kg weighs. donor2 (earlier) 20 + 10 kg in 2; donor (later) 20 + 5 + 5 kg in 3.
    set_settings(ranking_weight_completed=0, ranking_weight_kg=100, ranking_weight_consistency=0, ranking_weight_rating=0)
    completed(client, donor2, charity, received="10", note="half")
    completed(client, donor, charity, received="5", note="a quarter")
    completed(client, donor, charity, received="5", note="a quarter")
    entries = _top(client, charity[1])["entries"]
    assert entries[0]["score"] == entries[1]["score"] == 100.0
    assert [e["completed_donations"] for e in entries] == [3, 2]
    assert entries[0]["organization"]["id"] == str(donor[0].id)  # more completed donations first, before registration


def test_fr_ora_02_top_n_for_each_period_visible_to_approved_accounts_and_administrators(client, donor, donor2, charity, admin, ai):
    completed(client, donor, charity)
    completed(client, donor2, charity)
    set_settings(top_contributors_n=1)
    assert len(_top(client, charity[1])["entries"]) == 1
    school = make_account(category=OrgCategory.SCHOOL, name="Model School")
    assert len(_top(client, login(client, school))["entries"]) == 1
    assert len(_top(client, admin[1])["entries"]) == 1
    q = _top(client, charity[1], period="QUARTER")
    assert (q["from"], q["to"]) == ("2026-10-01", "2026-11-21")
    y = _top(client, charity[1], period="YEAR", **{"from": "2025-05-05"})
    assert (y["from"], y["to"], y["entries"]) == ("2025-01-01", "2025-12-31", [])
    c = _top(client, charity[1], period="CUSTOM", **{"from": "2026-11-20", "to": "2026-11-30"})
    assert (c["from"], c["to"]) == ("2026-11-20", "2026-11-21")
    bad = client.get("/api/v1/recognition/top-contributors", headers=charity[1], params={"period": "CUSTOM", "from": "2026-11-20"})
    assert (bad.status_code, bad.json()["error"]["fields"][0]) == (400, {"field": "to", "code": "FIELD_REQUIRED"})
    bad = client.get("/api/v1/recognition/top-contributors", headers=charity[1], params={"period": "CUSTOM", "from": "2026-11-20", "to": "2026-11-01"})
    assert bad.json()["error"]["fields"][0] == {"field": "to", "code": "VALUE_OUT_OF_RANGE"}
    assert client.get("/api/v1/recognition/top-contributors", headers=charity[1], params={"period": "WEEK"}).status_code == 400
    pending = make_account(category=OrgCategory.BUSINESS, status=AccountStatus.PENDING, name="Pending Shop")
    assert client.get("/api/v1/recognition/top-contributors", headers=login(client, pending), params={"period": "MONTH"}).status_code == 403


def test_c3_only_approved_donators_with_a_completed_donation_are_ranked(client, donor, donor2, charity, ai):
    completed(client, donor, charity)
    completed(client, donor2, charity)
    set_status(donor2[0].id, AccountStatus.SUSPENDED)
    assert [e["organization"]["id"] for e in _top(client, charity[1])["entries"]] == [str(donor[0].id)]


def test_fr_ora_07_sponsored_placements_never_affect_the_ranking(client, donor, donor2, charity, admin, ai):
    completed(client, donor, charity)
    completed(client, donor, charity)
    completed(client, donor2, charity)
    before = _top(client, charity[1])["entries"]
    assert _place(client, admin[1], donor2[0].id, label="SPONSORED").status_code == 201
    assert _place(client, admin[1], donor2[0].id, label="FEATURED").status_code == 201
    assert _top(client, charity[1])["entries"] == before


# ---- placements (FR-ORA-03/04/06) ---------------------------------------------------------------------------------------


def test_fr_ora_03_06_create_rules_and_admin_log(client, donor, charity, admin, ai):
    r = _place(client, admin[1], donor[0].id)
    assert r.status_code == 201, r.text
    p = r.json()["placement"]
    assert (p["label"], p["start_date"], p["end_date"], p["active_today"], p["version"]) == ("FEATURED", "2026-11-21", "2026-11-27", True, 1)
    assert _place(client, admin[1], charity[0].id).json()["error"]["fields"][0] == {"field": "organization_id", "code": "VALUE_OUT_OF_RANGE"}
    assert _place(client, admin[1], charity[0].id, label="SPONSORED").status_code == 201  # any Approved organization
    pending = make_account(category=OrgCategory.BUSINESS, status=AccountStatus.PENDING, name="Pending Shop")
    r = _place(client, admin[1], pending.id)
    assert (r.status_code, code(r), r.json()["error"]["current_status"]) == (409, "INVALID_STATUS", "PENDING")
    assert _place(client, admin[1], uuid.uuid4()).status_code == 404
    assert _place(client, admin[1], admin[0].id).status_code == 404
    assert _place(client, admin[1], donor[0].id, start=-1).json()["error"]["fields"][0] == {"field": "start_date", "code": "VALUE_OUT_OF_RANGE"}
    assert _place(client, admin[1], donor[0].id, days=-1).json()["error"]["fields"][0] == {"field": "end_date", "code": "VALUE_OUT_OF_RANGE"}
    r = client.post("/api/v1/admin/placements", headers=admin[1], json={"label": "FEATURED", "start_date": "2026-11-21", "end_date": "2026-11-22"})
    assert r.json()["error"]["fields"][0] == {"field": "organization_id", "code": "FIELD_REQUIRED"}
    assert _place(client, donor[1], donor[0].id).status_code == 403
    with new_session() as s:
        assert s.execute(select(AdminActionLog.action).where(AdminActionLog.target_id == uuid.UUID(p["id"]))).scalars().all() == ["PLACEMENT_CREATED"]


def test_fr_ora_06_at_most_five_active_on_any_day_a_sixth_is_refused(client, donor, admin, ai):
    for _ in range(5):
        assert _place(client, admin[1], donor[0].id, start=1, days=3).status_code == 201  # 22–25 Nov
    r = _place(client, admin[1], donor[0].id, start=4, days=5)  # 25–30 Nov: the 25th is full
    assert (r.status_code, code(r)) == (409, "LIMIT_REACHED")
    assert _place(client, admin[1], donor[0].id, start=5, days=5).status_code == 201  # from the 26th
    set_settings(max_active_placements=6)
    assert _place(client, admin[1], donor[0].id, start=1, days=0).status_code == 201  # the administrator-set maximum


def test_fr_ora_06_two_creates_at_the_cap_at_the_same_moment_one_wins(client, donor, admin, ai):
    for _ in range(4):
        _place(client, admin[1], donor[0].id)
    barrier, results = threading.Barrier(2), []

    def go() -> None:
        s = new_session()
        barrier.wait()
        try:
            service.create_placement(s, admin[0].id, donor[0].id, "FEATURED", TODAY, TODAY + timedelta(days=2))
            results.append("created")
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == ["LIMIT_REACHED", "created"]  # platform_settings lock (SD §6.5)


def test_fr_ora_06_edit_with_version_noop_and_remove(client, donor, charity, admin, fixed_clock, ai):
    p = _place(client, admin[1], donor[0].id).json()["placement"]
    url = f"/api/v1/admin/placements/{p['id']}"
    same = {"label": "FEATURED", "start_date": p["start_date"], "end_date": p["end_date"], "expected_version": 1}
    assert client.patch(url, headers=admin[1], json=same).json()["placement"]["version"] == 1  # no-op (GR-08)
    r = client.patch(url, headers=admin[1], json=same | {"label": "SPONSORED", "end_date": "2026-12-05"})
    assert (r.status_code, r.json()["placement"]["label"], r.json()["placement"]["version"]) == (200, "SPONSORED", 2)
    stale = client.patch(url, headers=admin[1], json=same)
    assert (stale.status_code, code(stale), stale.json()["error"]["current_version"]) == (409, "PLACEMENT_CHANGED", 2)
    assert client.patch(url, headers=admin[1], json={k: v for k, v in same.items() if k != "expected_version"}).status_code == 400
    with new_session() as s:
        log = s.execute(select(AdminActionLog).where(AdminActionLog.action == "PLACEMENT_UPDATED")).scalar_one()
        assert (log.details["old"]["label"], log.details["new"]["label"]) == ("FEATURED", "SPONSORED")
    assert client.delete(url, headers=admin[1]).status_code == 204
    assert _active(client, charity[1]) == []
    again = client.delete(url, headers=admin[1])
    assert (again.status_code, again.json()["error"]["current_status"]) == (409, "REMOVED")
    with new_session() as s:
        assert s.get(Placement, uuid.UUID(p["id"])).removed_at is not None  # kept (GR-11)
    old = _place(client, admin[1], donor[0].id, days=1).json()["placement"]
    fixed_clock.advance(days=3)
    admin_h = login(client, admin[0])
    r = client.patch(f"/api/v1/admin/placements/{old['id']}", headers=admin_h, json=same | {"expected_version": 1})
    assert (r.status_code, r.json()["error"]["current_status"]) == (409, "ENDED")


def test_fr_ora_04_06_shown_to_approved_accounts_featured_first_hidden_when_restricted_ends_automatically(client, donor, donor2, charity,
                                                                                                        admin, fixed_clock, ai):
    sponsored = _place(client, admin[1], donor2[0].id, label="SPONSORED").json()["placement"]
    featured = _place(client, admin[1], donor[0].id, days=2).json()["placement"]
    _place(client, admin[1], donor[0].id, start=3)  # scheduled: not shown yet
    assert [p["id"] for p in _active(client, charity[1])] == [featured["id"], sponsored["id"]]
    school = make_account(category=OrgCategory.SCHOOL, name="Model School")
    assert len(_active(client, login(client, school))) == 2  # every Approved account
    browse = client.get("/api/v1/browse/offers", headers=charity[1])
    assert [p["id"] for p in browse.json()["featured"]] == [featured["id"], sponsored["id"]]  # the 2.5 slot
    assert client.get("/api/v1/placements/active", headers=admin[1]).status_code == 403
    set_status(donor2[0].id, AccountStatus.SUSPENDED)
    assert [p["id"] for p in _active(client, charity[1])] == [featured["id"]]  # hidden while restricted
    assert len(client.get("/api/v1/admin/placements", headers=admin[1]).json()["items"]) == 3  # administrators still see it
    fixed_clock.advance(days=3)  # featured ended on the 23rd; no job needed (GR-09)
    h = login(client, charity[0])
    assert [p["organization"]["id"] for p in _active(client, h)] == [str(donor[0].id)]  # the scheduled one started on the 24th
    admin_h = login(client, admin[0])
    listed = client.get("/api/v1/admin/placements", headers=admin_h).json()
    assert featured["id"] not in [p["id"] for p in listed["items"]]
    assert featured["id"] in [p["id"] for p in client.get("/api/v1/admin/placements", headers=admin_h,
                                                            params={"include_ended": True}).json()["items"]]


# ---- suggestions (FR-ORA-09) --------------------------------------------------------------------------------------------


def test_fr_ora_09_suggestions_are_the_last_completed_month_top_n(client, donor, charity, admin, fixed_clock, ai):
    completed(client, donor, charity)  # 21 Nov
    assert client.get("/api/v1/admin/placements/suggestions", headers=admin[1]).json()["entries"] == []  # October
    assert client.get("/api/v1/admin/placements/suggestions", headers=charity[1]).status_code == 403
    fixed_clock.advance(days=11)  # 2 Dec: November is the last completed month
    admin_h = login(client, admin[0])
    entries = client.get("/api/v1/admin/placements/suggestions", headers=admin_h).json()["entries"]
    assert [e["organization"]["id"] for e in entries] == [str(donor[0].id)]
    assert _place(client, admin_h, entries[0]["organization"]["id"], start=11).status_code == 201  # "Feature" from 2 Dec
