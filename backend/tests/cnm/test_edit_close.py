"""Edit and close (FR-CNM-04, T3/T6/T7, GR-08, GR-10, GR-11)."""

from __future__ import annotations

import threading
import uuid

from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.auth.models import Category as OrgCategory
from app.core.db import new_session
from app.modules.cnm.models import RequestEdit, RequestEditChange, RequestMatchEntry, RequestStatusLog, RequestWindow
from app.modules.na.models import Notification
from tests.cnm.conftest import apply, code, create, d, fields, stored, tick
from tests.conftest import login, make_account


def _patch(client, h, req, **body):  # noqa: ANN001, ANN003, ANN202
    tick()
    return client.patch(f"/api/v1/requests/{req['id']}", headers=h, json={"expected_version": req["version"], **body})


def _close(client, h, req, reason=None):  # noqa: ANN001, ANN202
    tick()
    return client.post(f"/api/v1/requests/{req['id']}/close", headers=h, json={} if reason is None else {"reason": reason})


def _logs(request_id) -> list[tuple[str | None, str, str, str | None]]:  # noqa: ANN001
    with new_session() as s:
        return [(x.from_status, x.to_status, x.event, x.reason) for x in s.execute(
            select(RequestStatusLog).where(RequestStatusLog.request_id == uuid.UUID(str(request_id)))
            .order_by(RequestStatusLog.created_at, RequestStatusLog.id)).scalars()]


# ---- edit -----------------------------------------------------------------------------------------------------


def test_fr_cnm_04_edit_bumps_version_records_old_new_runs_p3_and_tr5(client, charity, matching):
    acc, h = charity
    donor = make_account(category=OrgCategory.BUSINESS)
    matching.recipients = [donor.id]
    req = create(client, h)
    r = _patch(client, h, req, quantity="10", urgency="MEDIUM")
    assert r.status_code == 200, r.text
    body = r.json()
    assert (body["request"]["version"], body["request"]["quantity"], body["request"]["urgency"]) == (2, "10.00", "MEDIUM")
    assert body["cancelled_proposals_count"] == 1
    assert matching.p3 == [(uuid.UUID(req["id"]), "REQUEST_EDITED")] and len(matching.p8) == 2  # TR4 + TR5
    with new_session() as s:
        changes = {(c.field_name, c.old_value, c.new_value) for c in s.execute(select(RequestEditChange)).scalars()}
        notes = {(n.recipient_id, n.event_code) for n in s.execute(select(Notification)).scalars()}
    assert changes == {("quantity", "8.00", "10.00"), ("urgency", "LOW", "MEDIUM")}
    assert notes == {(donor.id, "PROPOSAL_CANCELLED")}
    history = client.get(f"/api/v1/requests/{req['id']}/history", headers=h).json()
    assert history["edit_history"][0]["actor_name"] == "Al-Khair Charity"
    assert [c["field"] for c in history["edit_history"][0]["changes"]] == ["quantity", "urgency"]


def test_gr_08_no_op_edit_changes_nothing(client, charity, matching):
    _, h = charity
    req = create(client, h)
    r = _patch(client, h, req, quantity="8.00", item_name=" Rice ")
    assert r.status_code == 200 and r.json()["request"]["version"] == 1 and r.json()["cancelled_proposals_count"] == 0
    assert matching.p3 == []
    with new_session() as s:
        assert s.execute(select(RequestEdit)).first() is None


def test_gr_08_stale_version_is_request_changed(client, charity):
    _, h = charity
    req = create(client, h)
    assert _patch(client, h, req, quantity="9").status_code == 200
    r = _patch(client, h, req, quantity="10")  # still version 1
    assert (r.status_code, code(r), r.json()["error"]["current_version"]) == (409, "REQUEST_CHANGED", 2)
    assert stored(req["id"]).quantity == 9


def test_fr_cnm_04_edit_only_while_effectively_open(client, charity, offer, fixed_clock):
    acc, h = charity
    matched = create(client, h)
    apply(matched["id"], offer["id"], "8")
    r = _patch(client, h, matched, notes="x")
    assert (code(r), r.json()["error"]["current_status"]) == ("INVALID_STATUS", "MATCHED")
    late = create(client, h, open_until=d(1))
    fixed_clock.advance(days=2)
    h = login(client, acc)
    r = _patch(client, h, late, notes="x")
    assert (code(r), r.json()["error"]["current_status"]) == ("INVALID_STATUS", "EXPIRED")


def test_fr_cnm_04_other_receivers_get_not_found(client, charity):
    _, h = charity
    req = create(client, h)
    other = login(client, make_account(category=OrgCategory.CHARITY))
    assert code(_patch(client, other, req, notes="x")) == "NOT_FOUND"
    assert code(_close(client, other, req)) == "NOT_FOUND"


def test_fr_cnm_04_field_locked_with_a_confirmed_match(client, charity, offer):
    _, h = charity
    req = create(client, h)
    apply(req["id"], offer["id"], "3")
    r = _patch(client, h, req, item_name="Sugar", category="OTHER", unit="LITRES")
    assert fields(r) == {("item_name", "FIELD_LOCKED"), ("category", "FIELD_LOCKED"), ("unit", "FIELD_LOCKED")}
    ok = _patch(client, h, req, item_name="Rice", category="PACKAGED_FOOD", unit="KG", notes="unchanged locked fields are fine")
    assert ok.status_code == 200 and ok.json()["request"]["notes"] == "unchanged locked fields are fine"


def test_fr_cnm_04_quantity_below_matched_is_refused(client, charity, offer):
    _, h = charity
    req = create(client, h)
    apply(req["id"], offer["id"], "6")
    assert fields(_patch(client, h, req, quantity="5.99")) == {("quantity", "QUANTITY_BELOW_MATCHED")}
    assert stored(req["id"]).quantity == 8


def test_fr_cnm_04_t3_quantity_equal_to_matched_moves_to_matched(client, charity, offer, matching):
    acc, h = charity
    req = create(client, h)
    apply(req["id"], offer["id"], "6")
    r = _patch(client, h, req, quantity="6")
    assert r.status_code == 200, r.text
    out = r.json()["request"]
    assert (out["status"], out["remaining_quantity"], out["allowed_actions"]) == ("MATCHED", "0.00", ["CLOSE"])
    assert _logs(req["id"])[-1] == ("OPEN", "MATCHED", "QUANTITY_EDITED_TO_MATCHED", None)
    assert matching.p3 == [(uuid.UUID(req["id"]), "REQUEST_EDITED")]  # P3 still runs


def test_gr_11_edited_windows_keep_ids_and_removed_rows(client, charity):
    _, h = charity
    keep = {"date": d(1), "start_time": "10:00", "end_time": "12:00"}
    req = create(client, h, collection_windows=[keep, {"date": d(2), "start_time": "09:00", "end_time": "10:00"}])
    kept_id = next(w["id"] for w in req["collection_windows"] if w["date"] == d(1))
    r = _patch(client, h, req, collection_windows=[keep, {"date": d(2), "start_time": "13:00", "end_time": "14:00"}])
    windows = r.json()["request"]["collection_windows"]
    assert len(windows) == 2 and kept_id in {w["id"] for w in windows}
    with new_session() as s:
        removed = s.execute(select(RequestWindow).where(RequestWindow.removed_at.is_not(None))).scalars().all()
    assert [(w.date.isoformat(), f"{w.start_time:%H:%M}") for w in removed] == [(d(2), "09:00")]


def test_fr_cnm_04_edit_rechecks_changed_dates_only(client, charity, fixed_clock):
    acc, h = charity
    req = create(client, h, open_until=d(3), collection_windows=[{"date": d(1), "start_time": "10:00", "end_time": "12:00"}])
    fixed_clock.advance(days=2)  # the window has ended; open_until still ahead
    h = login(client, acc)
    assert _patch(client, h, req, notes="still fine").status_code == 200  # unchanged ended window is kept
    req = client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]
    assert fields(_patch(client, h, req, open_until=d(1))) == {("open_until", "START_IN_PAST")}


def test_gr_08_two_edits_at_the_same_moment_one_wins(app, client, charity):
    _, h = charity
    req = create(client, h)
    barrier, results = threading.Barrier(2), []

    def edit(q: str) -> None:
        c = TestClient(app, raise_server_exceptions=False)
        barrier.wait()
        results.append(c.patch(f"/api/v1/requests/{req['id']}", headers=h, json={"expected_version": 1, "quantity": q}).status_code)

    threads = [threading.Thread(target=edit, args=(q,)) for q in ("9", "10")]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == [200, 409]
    assert stored(req["id"]).version == 2


# ---- close ----------------------------------------------------------------------------------------------------


def test_fr_cnm_04_t6_close_open_with_optional_reason_runs_p3(client, charity, matching):
    acc, h = charity
    req = create(client, h)
    r = _close(client, h, req, "  Covered by another donor  ")
    assert r.status_code == 200, r.text
    assert (r.json()["request"]["status"], r.json()["request"]["allowed_actions"]) == ("CLOSED", [])
    assert _logs(req["id"])[-1] == ("OPEN", "CLOSED", "CLOSED", "Covered by another donor")
    assert matching.p3 == [(uuid.UUID(req["id"]), "REQUEST_CLOSED")]
    other = create(client, h)
    assert _close(client, h, other).status_code == 200  # the reason is optional
    assert _logs(other["id"])[-1][3] is None


def test_fr_cnm_04_t7_close_matched_confirmed_matches_continue_and_donors_are_told(client, charity, donor, offer):
    _, h = charity
    req = create(client, h)
    match_id, _ = apply(req["id"], offer["id"], "8")
    r = _close(client, h, req)
    assert r.json()["request"]["status"] == "CLOSED"
    assert _logs(req["id"])[-1][:3] == ("MATCHED", "CLOSED", "CLOSED")
    with new_session() as s:
        entry = s.execute(select(RequestMatchEntry)).scalar_one()
        notes = [(n.recipient_id, n.event_code, n.target_type) for n in s.execute(select(Notification)).scalars()]
    assert entry.state == "CONFIRMED" and stored(req["id"]).matched_quantity == 8  # the donation continues
    assert notes == [(donor[0].id, "REQUEST_CLOSED_DONATION_CONTINUES", "MATCH")]


def test_fr_cnm_04_closed_never_reopens_and_expired_cannot_close(client, charity, fixed_clock):
    acc, h = charity
    req = create(client, h)
    _close(client, h, req)
    r = _close(client, h, req)
    assert (code(r), r.json()["error"]["current_status"]) == ("INVALID_STATUS", "CLOSED")
    assert code(_patch(client, h, {**req, "version": 1}, notes="x")) == "INVALID_STATUS"
    late = create(client, h, open_until=d(0))
    fixed_clock.advance(days=1)
    h = login(client, acc)
    assert client.post(f"/api/v1/requests/{late['id']}/close", headers=h, json={}).json()["error"]["current_status"] == "EXPIRED"


def test_gr_14_close_reason_at_most_500(client, charity):
    _, h = charity
    req = create(client, h)
    assert fields(_close(client, h, req, "x" * 501)) == {("reason", "LENGTH_INVALID")}
    assert client.post(f"/api/v1/requests/{req['id']}/close", headers=h).status_code == 200  # no body at all
