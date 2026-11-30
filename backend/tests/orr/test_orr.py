"""Module 2.13: FR-ORR-01…09 (reviews, ratings, review reports, moderation). Clock: 2026-11-21 09:00 UTC."""

from __future__ import annotations

import threading
import uuid

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.audit import AdminActionLog
from app.core.auth.models import Account, AccountStatus
from app.core.auth.models import Category as OrgCategory
from app.core.db import get_engine, new_session, unit_of_work
from app.core.errors import AppError
from app.core.permissions import Principal
from app.modules.dcc.models import Report, ReportStatusLog
from app.modules.na.models import Notification
from app.modules.orr import service
from app.modules.orr.models import Review, ReviewModerationLog
from tests.cnm.conftest import tick
from tests.conftest import login, make_account, set_status
from tests.dcc.conftest import code
from tests.orr.conftest import CLOTHING, by_charity, by_donor, completed, donation, field, review


def _principal(account_id) -> Principal:  # noqa: ANN001
    with new_session() as s:
        return Principal.of(s.get(Account, account_id), uuid.uuid4())


def _reviews(client, h, org_id, page=1):  # noqa: ANN001, ANN201
    r = client.get(f"/api/v1/organizations/{org_id}/reviews", headers=h, params={"page": page})
    assert r.status_code == 200, r.text
    return r.json()


def _notes(event: str) -> list[Notification]:
    with new_session() as s:
        return list(s.execute(select(Notification).where(Notification.event_code == event)).scalars())


def _report(client, h, review_id, reason="This review is unfair.", crid=None):  # noqa: ANN001, ANN201
    r = client.post(f"/api/v1/reviews/{review_id}/reports", headers=h, json={"client_request_id": crid or str(uuid.uuid4()), "reason": reason})
    tick()
    return r


# ---- create (FR-ORR-01…04, 08) -----------------------------------------------------------------------------------------


def test_fr_orr_01_02_charity_reviews_donor_with_freshness_for_food_and_quantity_matched(client, donor, charity, ai):
    did = completed(client, donor, charity, received="18", note="2 kg short")
    r = review(client, charity[1], did, by_charity(quantity_matched=False, comment="  Rice was fine; 2 kg short.  "))
    assert r.status_code == 201, r.text
    rv = r.json()["review"]
    assert rv["direction"] == "RECEIVER_REVIEWS_DONOR"
    assert (rv["overall_rating"], rv["quality_rating"], rv["condition_rating"], rv["freshness_rating"], rv["quantity_matched"]) == (5, 4, 5, 4, False)
    assert (rv["communication_rating"], rv["coordination_rating"], rv["punctuality_rating"]) == (None, None, None)
    assert rv["comment"] == "Rice was fine; 2 kg short."  # trimmed (GR-14)
    assert (rv["reviewer"]["id"], rv["reviewee"]["id"], rv["visibility"]) == (str(charity[0].id), str(donor[0].id), "VISIBLE")


def test_fr_orr_01_freshness_only_for_food(client, donor, charity, ai):
    food = completed(client, donor, charity)
    assert field(review(client, charity[1], food, by_charity(freshness_rating=...))) == ("freshness_rating", "FIELD_REQUIRED")
    clothes = completed(client, donor, charity, received="10", **CLOTHING)
    assert field(review(client, charity[1], clothes, by_charity())) == ("freshness_rating", "VALUE_OUT_OF_RANGE")
    r = review(client, charity[1], clothes, by_charity(freshness_rating=...))
    assert r.status_code == 201 and r.json()["review"]["freshness_rating"] is None


@pytest.mark.parametrize(("over", "expected"), [
    ({"quality_rating": ...}, ("quality_rating", "FIELD_REQUIRED")),
    ({"overall_rating": 6}, ("overall_rating", "VALUE_OUT_OF_RANGE")),
    ({"condition_rating": 0}, ("condition_rating", "VALUE_OUT_OF_RANGE")),
    ({"quality_rating": 4.5}, ("quality_rating", "VALUE_OUT_OF_RANGE")),
    ({"quality_rating": "4"}, ("quality_rating", "VALUE_OUT_OF_RANGE")),
    ({"quantity_matched": ...}, ("quantity_matched", "FIELD_REQUIRED")),
    ({"communication_rating": 5}, ("communication_rating", "VALUE_OUT_OF_RANGE")),  # the other direction
    ({"comment": "x" * 501}, ("comment", "LENGTH_INVALID")),
])
def test_fr_orr_02_ratings_required_integers_1_to_5_comment_at_most_500(client, donor, charity, ai, over, expected):
    did = completed(client, donor, charity)
    r = review(client, charity[1], did, by_charity(**over))
    assert r.status_code == 400 and field(r) == expected


def test_fr_orr_03_donor_reviews_charity_communication_coordination_punctuality_overall(client, donor, charity, ai):
    did = completed(client, donor, charity)
    assert field(review(client, donor[1], did, by_donor(quality_rating=4))) == ("quality_rating", "VALUE_OUT_OF_RANGE")
    assert field(review(client, donor[1], did, by_donor(quantity_matched=True))) == ("quantity_matched", "VALUE_OUT_OF_RANGE")
    assert field(review(client, donor[1], did, by_donor(punctuality_rating=...))) == ("punctuality_rating", "FIELD_REQUIRED")
    r = review(client, donor[1], did, by_donor(comment="   "))
    assert r.status_code == 201, r.text
    rv = r.json()["review"]
    assert (rv["direction"], rv["communication_rating"], rv["coordination_rating"], rv["punctuality_rating"], rv["overall_rating"]) == (
        "DONOR_REVIEWS_RECEIVER", 5, 4, 3, 4)
    assert (rv["quality_rating"], rv["freshness_rating"], rv["quantity_matched"], rv["comment"]) == (None, None, None, None)


def test_fr_orr_04_one_review_per_party_repeat_returns_it_never_edited_or_deleted(client, donor, charity, ai):
    did = completed(client, donor, charity)
    body = by_charity()
    first = review(client, charity[1], did, body)
    assert first.status_code == 201
    again = review(client, charity[1], did, body)  # same client_request_id (GR-08)
    assert again.status_code == 200 and again.json()["review"]["id"] == first.json()["review"]["id"]
    second = review(client, charity[1], did, by_charity(overall_rating=1))
    assert (second.status_code, code(second)) == (409, "ALREADY_EXISTS")
    assert review(client, donor[1], did, by_donor()).status_code == 201  # the other party still may
    rid = first.json()["review"]["id"]
    assert client.patch(f"/api/v1/reviews/{rid}", headers=charity[1], json={"overall_rating": 1}).status_code in (404, 405)
    assert client.delete(f"/api/v1/reviews/{rid}", headers=charity[1]).status_code in (404, 405)
    for sql in ("UPDATE review SET overall_rating = 1 WHERE id = :id", "UPDATE review SET comment = 'x' WHERE id = :id",
                "DELETE FROM review WHERE id = :id"):
        with pytest.raises(DBAPIError), get_engine().begin() as conn:
            conn.execute(text(sql), {"id": rid})


def test_fr_orr_04_two_reviews_by_the_same_party_at_the_same_moment_store_one(client, donor, charity, ai):
    did = completed(client, donor, charity)
    p = _principal(charity[0].id)
    barrier, results = threading.Barrier(2), []

    def go() -> None:
        s = new_session()
        values = by_charity()
        crid = uuid.UUID(values.pop("client_request_id"))
        barrier.wait()
        try:
            _out, created = service.create_review(s, p, uuid.UUID(did), crid, values)
            results.append("created" if created else "repeat")
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == ["ALREADY_EXISTS", "created"]
    with new_session() as s:
        assert len(s.execute(select(Review)).scalars().all()) == 1


def test_fr_orr_08_only_the_two_accounts_and_only_after_completion(client, donor, charity, charity2, admin, ai):
    active = donation(client, donor, charity)
    r = review(client, charity[1], active, by_charity())
    assert (r.status_code, code(r), r.json()["error"]["current_status"]) == (409, "INVALID_STATUS", "MATCHED")
    did = completed(client, donor, charity)
    assert (review(client, charity2[1], did, by_charity()).status_code, "other charity") == (404, "other charity")
    school = make_account(category=OrgCategory.SCHOOL, name="Model School")
    assert review(client, login(client, school), did, by_charity()).status_code == 403
    assert review(client, admin[1], did, by_charity()).status_code == 403
    assert review(client, charity[1], str(uuid.uuid4()), by_charity()).status_code == 404


def test_c10_review_is_an_allowed_action_until_my_side_reviewed(client, donor, charity, ai):
    did = completed(client, donor, charity)

    def actions(h):  # noqa: ANN001, ANN202
        return client.get(f"/api/v1/donations/{did}", headers=h).json()["donation"]["allowed_actions"]

    assert "REVIEW" in actions(charity[1]) and "REVIEW" in actions(donor[1])
    review(client, charity[1], did, by_charity())
    assert "REVIEW" not in actions(charity[1]) and "REVIEW" in actions(donor[1])


# ---- ratings and lists (FR-ORR-05/06) ----------------------------------------------------------------------------------


def test_fr_orr_05_average_of_visible_overall_ratings_one_decimal_with_count(client, donor, charity, charity2, ai):
    assert _reviews(client, charity[1], donor[0].id)["rating"] is None  # "No ratings yet"
    assert client.get(f"/api/v1/organizations/{donor[0].id}", headers=charity[1]).json()["organization"]["rating"] is None
    for h, overall in ((charity, 5), (charity, 4), (charity2, 4)):
        did = completed(client, donor, h)
        review(client, h[1], did, by_charity(overall_rating=overall))
    page = _reviews(client, charity[1], donor[0].id)
    assert page["rating"] == {"average": 4.3, "count": 3}  # 13 / 3 = 4.33 → 4.3
    profile = client.get(f"/api/v1/organizations/{donor[0].id}", headers=charity2[1]).json()["organization"]
    assert profile["rating"] == {"average": 4.3, "count": 3}  # the 2.1 stub replaced


def test_fr_orr_05_browse_and_proposal_cards_carry_the_rating(client, donor, charity, ai):
    did = completed(client, donor, charity)
    review(client, charity[1], did, by_charity(overall_rating=3))
    with new_session() as s:
        from app.modules.aidm import stubs

        assert stubs.organization_rating(s.get(Account, donor[0].id)) == {"average": 3.0, "count": 1}  # the 2.5 stub replaced


def test_fr_orr_06_newest_first_with_date_ratings_comment_and_the_reviewer_current_name(client, donor, charity, charity2, ai):
    first = completed(client, donor, charity)
    review(client, charity[1], first, by_charity(comment="First."))
    second = completed(client, donor, charity2)
    review(client, charity2[1], second, by_charity(comment="Second."))
    with unit_of_work() as uow:
        uow.session.get(Account, charity[0].id).name = "Al-Khair Charity (renamed)"
    page = _reviews(client, donor[1], donor[0].id)
    assert [x["comment"] for x in page["items"]] == ["Second.", "First."]
    assert page["items"][1]["reviewer"]["name"] == "Al-Khair Charity (renamed)"
    assert (page["page"], page["page_size"], page["total"]) == (1, 20, 2)
    assert page["items"][0]["created_at"] and page["items"][0]["overall_rating"] == 5


def test_c5_reviews_follow_the_public_profile_rule(client, donor, charity, admin, ai):
    did = completed(client, donor, charity)
    review(client, charity[1], did, by_charity())
    set_status(donor[0].id, AccountStatus.SUSPENDED)
    assert client.get(f"/api/v1/organizations/{donor[0].id}/reviews", headers=charity[1]).status_code == 404
    assert _reviews(client, admin[1], donor[0].id)["total"] == 1  # administrators see every record


# ---- reports (FR-ORR-07) -----------------------------------------------------------------------------------------------


def test_fr_orr_07_any_approved_account_that_sees_a_review_may_report_it(client, donor, donor2, charity, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    crid = str(uuid.uuid4())
    r = _report(client, donor2[1], rid, "  Mentions a volunteer by name.  ", crid=crid)  # not a party of the donation
    assert r.status_code == 201, r.text
    assert r.json()["report"]["status"] == "OPEN"
    assert _report(client, donor2[1], rid, crid=crid).status_code == 200  # repeat (GR-08)
    again = _report(client, donor2[1], rid)
    assert (again.status_code, code(again)) == (409, "ALREADY_EXISTS")  # one unresolved per reporter
    assert _report(client, donor[1], rid).status_code == 201  # the reviewee too
    with new_session() as s:
        rep = s.execute(select(Report).where(Report.reporter_id == donor2[0].id)).scalar_one()
        assert (rep.type, str(rep.review_id), rep.match_id, rep.problem_type, rep.description) == (
            "REVIEW", rid, None, None, "Mentions a volunteer by name.")
        assert s.execute(select(ReportStatusLog.event).where(ReportStatusLog.report_id == rep.id)).scalar_one() == "FILED"
    assert {n.recipient_id for n in _notes("REPORT_RECEIVED")} == {donor2[0].id, donor[0].id}


def test_fr_orr_07_reason_required_at_most_500_and_only_approved_organizations(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    assert field(_report(client, donor2[1], rid, "   ")) == ("reason", "REASON_REQUIRED")
    assert field(_report(client, donor2[1], rid, "x" * 501)) == ("reason", "LENGTH_INVALID")
    assert _report(client, admin[1], rid).status_code == 403
    assert _report(client, donor2[1], str(uuid.uuid4())).status_code == 404
    set_status(donor2[0].id, AccountStatus.SUSPENDED)
    assert _report(client, donor2[1], rid).status_code == 403


# ---- moderation (FR-ORR-09, D-28) --------------------------------------------------------------------------------------


def _moderate(client, h, rid, action, reason="Checked the review."):  # noqa: ANN001, ANN201
    r = client.post(f"/api/v1/admin/reviews/{rid}/{action}", headers=h, json={"reason": reason})
    tick()
    return r


def test_fr_orr_09_remove_hides_the_review_leaves_the_average_and_notifies_reviewer_and_reporters(client, donor, donor2, charity, charity2,
                                                                                                 admin, ai):
    first = completed(client, donor, charity)
    rid = review(client, charity[1], first, by_charity(overall_rating=1)).json()["review"]["id"]
    second = completed(client, donor, charity2)
    review(client, charity2[1], second, by_charity(overall_rating=5))
    assert _reviews(client, donor[1], donor[0].id)["rating"] == {"average": 3.0, "count": 2}
    nr = _moderate(client, admin[1], rid, "remove")
    assert (nr.status_code, code(nr)) == (409, "NO_OPEN_REPORT")  # "a reported review"
    _report(client, donor[1], rid)
    _report(client, donor2[1], rid)
    r = _moderate(client, admin[1], rid, "remove", "Personal remarks.")
    assert r.status_code == 200, r.text
    assert r.json()["review"]["visibility"] == "REMOVED"
    page = _reviews(client, donor[1], donor[0].id)
    assert page["rating"] == {"average": 5.0, "count": 1} and [x["id"] for x in page["items"]] != [rid] and page["total"] == 1
    admin_page = _reviews(client, admin[1], donor[0].id)
    assert {x["visibility"] for x in admin_page["items"]} == {"VISIBLE", "REMOVED"}  # only administrators see removed reviews
    assert _report(client, charity2[1], rid).status_code == 404  # no longer visible, so not reportable
    with new_session() as s:
        reps = s.execute(select(Report).where(Report.review_id == uuid.UUID(rid))).scalars().all()
        assert {(x.status, x.resolution) for x in reps} == {("RESOLVED", "Personal remarks.")}
        log = s.execute(select(ReviewModerationLog)).scalar_one()
        assert (log.action, log.from_visibility, log.to_visibility, log.reason, log.admin_id) == (
            "REMOVE", "VISIBLE", "REMOVED", "Personal remarks.", admin[0].id)
        assert s.execute(select(AdminActionLog.action).where(AdminActionLog.target_id == uuid.UUID(rid))).scalars().all() == ["REVIEW_REMOVED"]
    decisions = _notes("REVIEW_DECISION")
    assert sorted(str(n.recipient_id) for n in decisions) == sorted([str(charity[0].id), str(donor[0].id), str(donor2[0].id)])
    assert {n.params["decision"] for n in decisions} == {"REMOVE"}
    again = _moderate(client, admin[1], rid, "remove")
    assert (again.status_code, code(again)) == (409, "NO_OPEN_REPORT")


def test_fr_orr_09_keep_leaves_the_review_visible_and_resolves_its_reports(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    _report(client, donor2[1], rid)
    r = _moderate(client, admin[1], rid, "keep", "A fair description.")
    assert r.status_code == 200 and r.json()["review"]["visibility"] == "VISIBLE"
    assert _reviews(client, donor[1], donor[0].id)["rating"]["count"] == 1
    assert {n.recipient_id for n in _notes("REVIEW_DECISION")} == {charity[0].id, donor2[0].id}
    assert _report(client, donor2[1], rid).status_code == 201  # resolved, so a new report is allowed
    assert _moderate(client, admin[1], rid, "remove").status_code == 200
    assert _report(client, donor[1], rid).status_code == 404  # removed reviews are not reportable
    with new_session() as s:
        assert [x.action for x in s.execute(select(ReviewModerationLog).order_by(ReviewModerationLog.created_at)).scalars()] == ["KEEP", "REMOVE"]


def test_fr_orr_09_a_reason_is_required_and_only_administrators_moderate(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    _report(client, donor2[1], rid)
    assert field(_moderate(client, admin[1], rid, "remove", "  ")) == ("reason", "REASON_REQUIRED")
    assert field(_moderate(client, admin[1], rid, "keep", "x" * 501)) == ("reason", "LENGTH_INVALID")
    assert _moderate(client, donor[1], rid, "remove").status_code == 403
    assert _moderate(client, admin[1], str(uuid.uuid4()), "remove").status_code == 404
    assert client.post(f"/api/v1/admin/reviews/{rid}/restore", headers=admin[1], json={"reason": "x"}).status_code == 404  # C8


def test_fr_orr_09_two_administrators_at_the_same_moment_one_decision(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    _report(client, donor2[1], rid)
    p = _principal(admin[0].id)
    barrier, results = threading.Barrier(2), []

    def go(action: str) -> None:
        s = new_session()
        barrier.wait()
        try:
            results.append(service.moderate(s, p, uuid.UUID(rid), action, "Decision.")["review"]["visibility"])
        except AppError as e:
            results.append(e.code)
        finally:
            s.close()

    threads = [threading.Thread(target=go, args=(a,)) for a in ("KEEP", "REMOVE")]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert "NO_OPEN_REPORT" in results and len(results) == 2
    with new_session() as s:
        assert len(s.execute(select(ReviewModerationLog)).scalars().all()) == 1


# ---- report queue, read only (C9) --------------------------------------------------------------------------------------


def test_c9_admin_report_queue_filters_by_type_and_opens_the_linked_review(client, donor, donor2, charity, admin, ai):
    did = completed(client, donor, charity)
    rid = review(client, charity[1], did, by_charity()).json()["review"]["id"]
    rep = _report(client, donor2[1], rid).json()["report"]["id"]
    active = donation(client, donor, charity)
    client.post(f"/api/v1/donations/{active}/reports", headers=charity[1],
                json={"client_request_id": str(uuid.uuid4()), "problem_type": "OTHER", "description": "Need a different time."})
    reviews_only = client.get("/api/v1/admin/reports", headers=admin[1], params={"type": "REVIEW"}).json()
    assert [x["id"] for x in reviews_only["items"]] == [rep]
    item = reviews_only["items"][0]
    assert (item["review_id"], item["donation_id"], item["reporter"]["id"]) == (rid, None, str(donor2[0].id))
    assert {p["id"] for p in item["parties"]} == {str(charity[0].id), str(donor[0].id)}
    assert client.get("/api/v1/admin/reports", headers=admin[1]).json()["total"] == 2
    assert client.get("/api/v1/admin/reports", headers=admin[1], params={"status": "RESOLVED"}).json()["total"] == 0
    detail = client.get(f"/api/v1/admin/reports/{rep}", headers=admin[1]).json()
    assert detail["review"]["id"] == rid and detail["report"]["status_history"][0]["event"] == "FILED"
    assert client.get("/api/v1/admin/reports", headers=donor[1]).status_code == 403
    assert client.get("/api/v1/admin/reports", headers=admin[1], params={"type": "OTHER"}).status_code == 400
