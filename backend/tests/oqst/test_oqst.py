"""Module 2.15: the §2.15 tag table and FR-OQST-01…07 (definitions, display, reassessment, recommendations, revocation).
Clock: 2026-11-21 09:00 UTC (Amman 12:00)."""

from __future__ import annotations

import threading
import uuid
from datetime import UTC, datetime

from sqlalchemy import select

from app.core.audit import AdminActionLog
from app.core.auth.models import Account, AccountStatus
from app.core.auth.models import Category as OrgCategory
from app.core.db import new_session
from app.core.errors import AppError
from app.modules.na.models import Notification
from app.modules.oqst import service
from app.modules.oqst.models import TagReassessmentRun, TagRecommendation
from tests.cnm.conftest import tick
from tests.conftest import login, make_account, set_status
from tests.dcc.conftest import code
from tests.oqst.conftest import by_charity, completed, review, set_settings


def _codes(client, h, org_id):  # noqa: ANN001, ANN201
    r = client.get(f"/api/v1/organizations/{org_id}", headers=h)
    assert r.status_code == 200, r.text
    return [t["code"] for t in r.json()["organization"]["tags"]]


def _notes(event: str, account_id) -> list[Notification]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event, Notification.recipient_id == account_id)).scalars())


def _rated(client, donor, charity, overall: int = 5) -> None:  # noqa: ANN001
    did = completed(client, donor, charity)
    assert review(client, charity[1], did, by_charity(overall_rating=overall)).status_code == 201


def _pending(account_id) -> list[TagRecommendation]:  # noqa: ANN001
    with new_session() as s:
        return list(s.execute(select(TagRecommendation).where(TagRecommendation.account_id == account_id,
                                                              TagRecommendation.status == "PENDING")).scalars())


# ---- definitions (FR-OQST-01/02/07, tag table) --------------------------------------------------------------------------


def test_fr_oqst_01_07_the_four_tags_with_names_icons_groups_modes_and_criteria(client, charity, admin):
    tags = {t["code"]: t for t in client.get("/api/v1/tags", headers=charity[1]).json()["tags"]}
    assert list(tags) == ["VERIFIED", "HIGHLY_RATED", "PREMIUM", "TOP_CONTRIBUTOR"]
    assert {c: (t["group"], t["mode"], sorted(t["applies_to"])) for c, t in tags.items()} == {
        "VERIFIED": ("QUALITY", "DERIVED", ["DONATOR", "RECEIVER", "VOLUNTEER_PROVIDER"]),
        "HIGHLY_RATED": ("QUALITY", "AUTOMATIC", ["DONATOR", "RECEIVER"]),
        "PREMIUM": ("QUALITY", "RECOMMENDED", ["DONATOR"]),
        "TOP_CONTRIBUTOR": ("CONTRIBUTION", "AUTOMATIC", ["DONATOR"]),
    }
    assert tags["HIGHLY_RATED"]["criteria"] == {"min_average": 4.5, "min_reviews": 5}
    assert tags["PREMIUM"]["criteria"] == {"min_average": 4.5, "min_reviews": 10, "min_completed": 20}
    assert tags["TOP_CONTRIBUTOR"]["criteria"] == {"top_n": 10}
    assert all(t["name_en"] and t["name_ar"] and t["icon"] and t["description_en"] and t["description_ar"] for t in tags.values())
    assert client.get("/api/v1/tags", headers=admin[1]).status_code == 200
    pending = make_account(category=OrgCategory.BUSINESS, status=AccountStatus.PENDING, name="Pending Shop")
    assert client.get("/api/v1/tags", headers=login(client, pending)).status_code == 403


def test_fr_oqst_02_administrators_edit_criteria_and_mode_with_the_version(client, charity, admin):
    url = "/api/v1/admin/tags/HIGHLY_RATED"
    r = client.put(url, headers=admin[1], json={"mode": "RECOMMENDED", "criteria": {"min_average": 4.6, "min_reviews": 6}, "expected_version": 1})
    assert r.status_code == 200, r.text
    assert (r.json()["tag"]["mode"], r.json()["tag"]["criteria"], r.json()["tag"]["version"]) == (
        "RECOMMENDED", {"min_average": 4.6, "min_reviews": 6}, 2)
    same = {"mode": "RECOMMENDED", "criteria": {"min_average": 4.6, "min_reviews": 6}, "expected_version": 2}
    assert client.put(url, headers=admin[1], json=same).json()["tag"]["version"] == 2  # no-op (GR-08)
    stale = client.put(url, headers=admin[1], json=same | {"expected_version": 1})
    assert (stale.status_code, code(stale), stale.json()["error"]["current_version"]) == (409, "TAG_CHANGED", 2)
    for criteria, field in (({"min_average": 5.5, "min_reviews": 6}, "min_average"), ({"min_average": 4.55, "min_reviews": 6}, "min_average"),
                            ({"min_average": 4.5}, "min_reviews"), ({"min_average": 4.5, "min_reviews": 0}, "min_reviews"),
                            ({"min_average": 4.5, "min_reviews": 5, "top_n": 3}, "top_n")):
        bad = client.put(url, headers=admin[1], json={"mode": "AUTOMATIC", "criteria": criteria, "expected_version": 2})
        assert (bad.status_code, bad.json()["error"]["fields"][0]["field"]) == (400, field)
    assert client.put(url, headers=admin[1], json=same | {"mode": "DERIVED"}).json()["error"]["fields"][0] == {"field": "mode", "code": "INVALID_FORMAT"}
    v = client.put("/api/v1/admin/tags/VERIFIED", headers=admin[1], json={"mode": "AUTOMATIC", "criteria": {}, "expected_version": 1})
    assert (v.status_code, v.json()["error"]["current_status"]) == (409, "DERIVED")
    assert client.put(url, headers=charity[1], json=same).status_code == 403
    top = client.put("/api/v1/admin/tags/TOP_CONTRIBUTOR", headers=admin[1], json={"mode": "AUTOMATIC", "criteria": {"top_n": 3}, "expected_version": 1})
    assert top.json()["tag"]["criteria"] == {"top_n": 3}  # the §2.14 N (brief C1)
    with new_session() as s:
        from app.core.settings import get_platform_settings

        st = get_platform_settings(s)
        assert (float(st.tag_highly_rated_min_average), st.tag_highly_rated_min_reviews, st.top_contributors_n) == (4.6, 6, 3)
        assert s.execute(select(AdminActionLog.action).where(AdminActionLog.action == "TAG_UPDATED")).scalars().all() == ["TAG_UPDATED"] * 2


# ---- display (FR-OQST-03/04/07) -----------------------------------------------------------------------------------------


def test_fr_oqst_03_04_verified_is_derived_for_every_approved_account_on_profiles_browse_proposals_and_admin(client, donor, charity, admin, ai):
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]
    school = make_account(category=OrgCategory.SCHOOL, name="Model School")
    assert _codes(client, charity[1], school.id) == ["VERIFIED"]
    completed(client, donor, charity)
    browse = client.get("/api/v1/browse/offers", headers=charity[1])
    assert browse.status_code == 200
    detail = client.get(f"/api/v1/admin/accounts/{donor[0].id}", headers=admin[1]).json()
    assert [t["code"] for t in detail["active_tags"]] == ["VERIFIED"]
    assert set(detail["active_tags"][0]) == {"code", "group", "name_en", "name_ar", "icon"}
    pending = make_account(category=OrgCategory.BUSINESS, status=AccountStatus.PENDING, name="Pending Shop")
    assert client.get(f"/api/v1/admin/accounts/{pending.id}", headers=admin[1]).json()["active_tags"] == []
    set_status(donor[0].id, AccountStatus.SUSPENDED)
    assert client.get(f"/api/v1/admin/accounts/{donor[0].id}", headers=admin[1]).json()["active_tags"] == []  # restricted: none shown


# ---- reassessment (FR-OQST-05/06) ---------------------------------------------------------------------------------------


def test_fr_oqst_05_06_automatic_tags_are_added_and_removed_at_reassessment_once_per_period(client, donor, charity, ai):
    set_settings(tag_highly_rated_min_reviews=1)
    _rated(client, donor, charity, overall=5)
    assert service.run_reassessment() == {"accounts": 2, "added": 1, "removed": 0, "recommended": 0}  # donor and charity assessed
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED", "HIGHLY_RATED"]
    assert len(_notes("TAG_ADDED", donor[0].id)) == 1
    assert service.run_reassessment() is None  # one run per period (2026-11)
    with new_session() as s:
        assert s.execute(select(TagReassessmentRun.period_key, TagReassessmentRun.status)).all() == [("2026-11", "DONE")]
    set_settings(tag_highly_rated_min_reviews=2)  # criteria edited: applied at the next reassessment
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED", "HIGHLY_RATED"]
    assert service.run_reassessment(key="T-2")["removed"] == 1
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]
    assert len(_notes("TAG_REMOVED", donor[0].id)) == 1


def test_fr_oqst_05_schedule_period_keys():
    day = datetime(2026, 12, 1, tzinfo=UTC).date()
    assert (service.period_key("DAILY", day), service.period_key("WEEKLY", day), service.period_key("MONTHLY", day)) == (
        "2026-12-01", "2026-W49", "2026-12")
    assert service.last_completed_quarter(day) == (datetime(2026, 7, 1).date(), datetime(2026, 9, 30).date())


def test_fr_oqst_05_two_workers_at_the_same_moment_one_run(client, donor, charity, ai):
    set_settings(tag_highly_rated_min_reviews=1)
    _rated(client, donor, charity)
    barrier, results = threading.Barrier(2), []

    def go() -> None:
        barrier.wait()
        results.append(service.run_reassessment(key="RACE"))

    threads = [threading.Thread(target=go) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results, key=lambda r: r is None) [1] is None and results.count(None) == 1
    assert len(_notes("TAG_ADDED", donor[0].id)) == 1


def test_top_contributor_is_the_top_n_of_the_last_completed_quarter(client, donor, donor2, charity, fixed_clock, ai):
    completed(client, donor, charity)
    completed(client, donor, charity)
    completed(client, donor2, charity)  # all in Q4 2026
    set_settings(top_contributors_n=1)
    service.run_reassessment(key="Q3")  # on 21 Nov the last completed quarter is Q3: nobody
    with new_session() as s:
        assert "TOP_CONTRIBUTOR" not in service.shown_codes(s, s.get(Account, donor[0].id))
    fixed_clock.set(datetime(2027, 1, 5, 9, tzinfo=UTC))  # Q4 2026 is now complete
    service.run_reassessment(key="Q4")
    with new_session() as s:
        assert service.shown_codes(s, s.get(Account, donor[0].id)) == ["VERIFIED", "TOP_CONTRIBUTOR"]
        assert service.shown_codes(s, s.get(Account, donor2[0].id)) == ["VERIFIED"]  # top N = 1


# ---- recommendations (FR-OQST-03/06) ------------------------------------------------------------------------------------


def test_fr_oqst_03_premium_is_recommended_and_assigned_only_when_an_administrator_approves(client, donor, charity, admin, ai):
    set_settings(tag_premium_min_reviews=1, tag_premium_min_completed=1)
    _rated(client, donor, charity)
    assert service.run_reassessment()["recommended"] == 1
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]  # not before approval
    queue = client.get("/api/v1/admin/tag-recommendations", headers=admin[1]).json()
    item = queue["items"][0]
    assert (queue["total"], item["tag"]["code"], item["action"], item["status"], item["organization"]["id"]) == (
        1, "PREMIUM", "ADD", "PENDING", str(donor[0].id))
    r = client.post(f"/api/v1/admin/tag-recommendations/{item['id']}/approve", headers=admin[1])
    assert (r.status_code, r.json()["recommendation"]["status"]) == (200, "APPROVED")
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED", "PREMIUM"]
    assert len(_notes("TAG_ADDED", donor[0].id)) == 1
    again = client.post(f"/api/v1/admin/tag-recommendations/{item['id']}/approve", headers=admin[1])
    assert (again.status_code, again.json()["error"]["current_status"]) == (409, "APPROVED")
    assert service.run_reassessment(key="T-2")["recommended"] == 0  # held and still met: nothing to recommend
    set_settings(tag_premium_min_completed=5)  # no longer met → recommended for removal (not removed)
    assert service.run_reassessment(key="T-3")["recommended"] == 1
    rem = _pending(donor[0].id)[0]
    assert rem.action == "REMOVE"
    d = client.post(f"/api/v1/admin/tag-recommendations/{rem.id}/dismiss", headers=admin[1])
    assert d.json()["recommendation"]["status"] == "DISMISSED"
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED", "PREMIUM"]  # dismissed: kept
    with new_session() as s:
        acts = s.execute(select(AdminActionLog.action).where(AdminActionLog.target_type == "tag_recommendation")
                         .order_by(AdminActionLog.created_at)).scalars().all()
        assert acts == ["TAG_RECOMMENDATION_APPROVED", "TAG_RECOMMENDATION_DISMISSED"]
    assert client.get("/api/v1/admin/tag-recommendations", headers=charity[1]).status_code == 403


def test_fr_oqst_03_a_recommendation_no_longer_applying_is_superseded(client, donor, charity, ai):
    set_settings(tag_premium_min_reviews=1, tag_premium_min_completed=1)
    _rated(client, donor, charity)
    service.run_reassessment(key="A")
    set_settings(tag_premium_min_completed=9)
    service.run_reassessment(key="B")
    assert _pending(donor[0].id) == []
    with new_session() as s:
        assert s.execute(select(TagRecommendation.status)).scalars().all() == ["SUPERSEDED"]


def test_fr_oqst_03_two_administrators_deciding_at_the_same_moment_one_wins(client, donor, charity, admin, ai):
    set_settings(tag_premium_min_reviews=1, tag_premium_min_completed=1)
    _rated(client, donor, charity)
    service.run_reassessment()
    rec_id = _pending(donor[0].id)[0].id
    barrier, results = threading.Barrier(2), []

    def go(approve: bool) -> None:
        s = new_session()
        barrier.wait()
        try:
            results.append(service.decide(s, admin[0].id, rec_id, approve)["recommendation"]["status"])
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(a,)) for a in (True, False)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert "INVALID_STATUS" in results and len(results) == 2


# ---- revoke / re-enable (FR-OQST-06, D-30) ------------------------------------------------------------------------------


def test_fr_oqst_06_a_revoked_tag_is_not_reassigned_until_re_enabled(client, donor, charity, admin, ai):
    set_settings(tag_highly_rated_min_reviews=1)
    _rated(client, donor, charity)
    service.run_reassessment(key="A")
    base = f"/api/v1/admin/accounts/{donor[0].id}/tags"
    assert client.post(f"{base}/HIGHLY_RATED/revoke", headers=admin[1], json={"reason": "  "}).json()["error"]["fields"][0]["code"] == "REASON_REQUIRED"
    assert client.post(f"{base}/HIGHLY_RATED/revoke", headers=admin[1], json={"reason": "Complaints under review."}).status_code == 204
    tick()
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]
    assert len(_notes("TAG_REMOVED", donor[0].id)) == 1
    twice = client.post(f"{base}/HIGHLY_RATED/revoke", headers=admin[1], json={"reason": "Again."})
    assert (twice.status_code, twice.json()["error"]["current_status"]) == (409, "REVOKED")
    service.run_reassessment(key="B")
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]  # still met, but revoked
    assert client.post(f"{base}/HIGHLY_RATED/re-enable", headers=admin[1]).status_code == 204
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED"]  # waits for the next reassessment
    service.run_reassessment(key="C")
    assert _codes(client, charity[1], donor[0].id) == ["VERIFIED", "HIGHLY_RATED"]
    not_revoked = client.post(f"{base}/HIGHLY_RATED/re-enable", headers=admin[1])
    assert (not_revoked.status_code, not_revoked.json()["error"]["current_status"]) == (409, "ACTIVE")
    with new_session() as s:
        acts = s.execute(select(AdminActionLog.action).where(AdminActionLog.target_id == donor[0].id)
                         .order_by(AdminActionLog.created_at)).scalars().all()
        assert acts == ["TAG_REVOKED", "TAG_RE_ENABLED"]


def test_fr_oqst_06_verified_can_be_revoked_and_comes_back_at_once_when_re_enabled(client, donor, charity, admin):
    base = f"/api/v1/admin/accounts/{charity[0].id}/tags/VERIFIED"
    assert client.post(f"{base}/revoke", headers=admin[1], json={"reason": "Registration document expired."}).status_code == 204
    tick()
    assert _codes(client, donor[1], charity[0].id) == []
    assert client.post(f"{base}/re-enable", headers=admin[1]).status_code == 204
    assert _codes(client, donor[1], charity[0].id) == ["VERIFIED"]
    assert (len(_notes("TAG_REMOVED", charity[0].id)), len(_notes("TAG_ADDED", charity[0].id))) == (1, 1)
    wrong = client.post(f"/api/v1/admin/accounts/{charity[0].id}/tags/PREMIUM/revoke", headers=admin[1], json={"reason": "x"})
    assert wrong.json()["error"]["fields"][0] == {"field": "code", "code": "VALUE_OUT_OF_RANGE"}  # Premium is for Donators
    assert client.post(f"/api/v1/admin/accounts/{uuid.uuid4()}/tags/VERIFIED/revoke", headers=admin[1], json={"reason": "x"}).status_code == 404
    assert client.post(f"/api/v1/admin/accounts/{admin[0].id}/tags/VERIFIED/revoke", headers=admin[1], json={"reason": "x"}).status_code == 404
    assert client.post(f"{base}/revoke", headers=donor[1], json={"reason": "x"}).status_code == 403
