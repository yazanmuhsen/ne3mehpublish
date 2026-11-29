"""The quantity ledger I2/I3/I4 and transitions T2/T4/T5 (FR-CNM-05, AC-CNM-43/46/49, Q-22, GR-06)."""

from __future__ import annotations

import threading
import uuid
from decimal import Decimal

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.db import new_session, unit_of_work
from app.core.errors import AppError
from app.modules.cnm import ledger
from app.modules.cnm.models import RequestMatchEntry, RequestStatusLog
from tests.cnm.conftest import apply, complete, create, d, release, stored
from tests.conftest import login


def _events(request_id) -> list[tuple[str | None, str, str, str]]:  # noqa: ANN001
    with new_session() as s:
        return [(x.from_status, x.to_status, x.event, x.actor_type) for x in s.execute(
            select(RequestStatusLog).where(RequestStatusLog.request_id == uuid.UUID(str(request_id)))
            .order_by(RequestStatusLog.created_at, RequestStatusLog.id)).scalars()]


def _refused(request_id, offer_id, quantity: str, unit: str = "KG") -> AppError:  # noqa: ANN001
    with pytest.raises(AppError) as e:
        apply(request_id, offer_id, quantity, unit)
    assert (e.value.code, e.value.http_status) == ("REQUEST_UNAVAILABLE", 409)
    return e.value


def test_ac_cnm_46_eight_kg_six_then_five_counts_six_and_two_then_refuses_a_third(client, charity, offer):
    _, h = charity
    req = create(client, h)
    _, first = apply(req["id"], offer["id"], "6")
    assert (first.counted, first.remaining, first.request_status, first.fully_covered) == (Decimal("6"), Decimal("2"), "OPEN", False)
    _, second = apply(req["id"], offer["id"], "5", actor_id=charity[0].id)
    assert (second.counted, second.remaining, second.request_status, second.fully_covered) == (Decimal("2"), Decimal("0"), "MATCHED", True)
    assert _events(req["id"])[-1] == ("OPEN", "MATCHED", "FULLY_MATCHED", "ORGANIZATION")  # T2
    _refused(req["id"], offer["id"], "1")  # Q-22
    detail = client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]
    assert (detail["matched_quantity"], detail["remaining_quantity"]) == ("8.00", "0.00")
    assert sorted(m["counted_quantity"] for m in detail["matches"]) == ["2.00", "6.00"]
    assert {m["state"] for m in detail["matches"]} == {"CONFIRMED"}


def test_ac_cnm_43_different_unit_counts_zero_and_the_request_stays_open(client, charity, offer):
    _, h = charity
    req = create(client, h)
    _, res = apply(req["id"], offer["id"], "10", unit="PIECES")
    assert (res.counted, res.remaining, res.request_status) == (Decimal("0"), Decimal("8"), "OPEN")
    r = stored(req["id"])
    assert (r.status, r.matched_quantity) == ("OPEN", 0)
    entry = client.get(f"/api/v1/requests/{req['id']}", headers=h).json()["request"]["matches"][0]
    assert (entry["offer_quantity"], entry["offer_unit"], entry["counted_quantity"]) == ("10.00", "PIECES", "0.00")


def test_ac_cnm_49_release_on_a_closed_request_lowers_matched_and_keeps_closed(client, charity, offer):
    _, h = charity
    req = create(client, h)
    a, _ = apply(req["id"], offer["id"], "3")
    b, _ = apply(req["id"], offer["id"], "2")
    client.post(f"/api/v1/requests/{req['id']}/close", headers=h, json={})
    res = release(a)
    assert (res.request_status, res.remaining) == ("CLOSED", Decimal("6"))
    assert complete(b).request_status == "CLOSED"
    r = stored(req["id"])
    assert (r.status, r.matched_quantity) == ("CLOSED", 2)
    assert [e[2] for e in _events(req["id"])] == ["CREATED", "CLOSED"]  # entries changed, status did not


def test_fr_cnm_05_i2_is_idempotent_per_match(client, charity, offer):
    _, h = charity
    req = create(client, h)
    mid, first = apply(req["id"], offer["id"], "5")
    _, again = apply(req["id"], offer["id"], "5", match_id=mid)
    assert again == first
    with new_session() as s:
        assert len(s.execute(select(RequestMatchEntry)).scalars().all()) == 1
    assert stored(req["id"]).matched_quantity == 5


def test_fr_cnm_05_t4_release_reopens_a_matched_request_once(client, charity, offer):
    _, h = charity
    req = create(client, h)
    a, _ = apply(req["id"], offer["id"], "6")
    apply(req["id"], offer["id"], "2")
    res = release(a)
    assert (res.counted, res.remaining, res.request_status) == (Decimal("6"), Decimal("6"), "OPEN")
    assert _events(req["id"])[-1] == ("MATCHED", "OPEN", "RELEASED_REOPENED", "SYSTEM")  # T4
    assert release(a) == res  # idempotent: subtracted once
    assert stored(req["id"]).matched_quantity == 2
    _, more = apply(req["id"], offer["id"], "10")  # open again: counts against the new remaining
    assert (more.counted, more.request_status) == (Decimal("6"), "MATCHED")


def test_fr_cnm_05_t5_fulfilled_when_the_last_confirmed_match_completes(client, charity, offer):
    _, h = charity
    req = create(client, h)
    a, _ = apply(req["id"], offer["id"], "6")
    b, _ = apply(req["id"], offer["id"], "2")
    assert complete(a).request_status == "MATCHED"  # b still in progress
    assert complete(b).request_status == "FULFILLED"
    assert _events(req["id"])[-1][:3] == ("MATCHED", "FULFILLED", "FULFILLED")
    assert stored(req["id"]).matched_quantity == 8  # completion keeps the counted quantity
    assert complete(b).request_status == "FULFILLED"  # idempotent


def test_fr_cnm_05_t5_release_of_the_last_zero_count_match_fulfils(client, charity, offer):
    _, h = charity
    req = create(client, h)
    zero, _ = apply(req["id"], offer["id"], "10", unit="PIECES")
    a, _ = apply(req["id"], offer["id"], "8")
    complete(a)
    assert stored(req["id"]).status == "MATCHED"  # the zero-count match is still in progress
    res = release(zero)
    assert (res.request_status, res.remaining) == ("FULFILLED", Decimal("0"))


def test_fr_cnm_05_completion_on_an_open_request_changes_no_status(client, charity, offer):
    _, h = charity
    req = create(client, h)
    a, _ = apply(req["id"], offer["id"], "3")
    assert complete(a).request_status == "OPEN"
    assert release(a).request_status == "OPEN"  # a completed entry is not released
    assert stored(req["id"]).matched_quantity == 3


def test_fr_cnm_05_unknown_match_returns_none(fixed_clock):
    assert release(uuid.uuid4()) is None and complete(uuid.uuid4()) is None


def test_pfr_cnm_03_i2_refused_on_an_effectively_expired_request(client, charity, offer, fixed_clock):
    _, h = charity
    req = create(client, h, open_until=d(0))
    fixed_clock.advance(days=1)
    assert _refused(req["id"], offer["id"], "1").extra["current_status"] == "EXPIRED"


def test_gr_06_two_confirmations_at_the_same_moment_count_once(client, charity, offer):
    _, h = charity
    req = create(client, h, quantity="2")
    barrier, results = threading.Barrier(2), []

    def confirm() -> None:
        barrier.wait()
        try:
            results.append(apply(req["id"], offer["id"], "2")[1].counted)
        except AppError as e:
            results.append(e.code)

    threads = [threading.Thread(target=confirm) for _ in range(2)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert len(results) == 2 and Decimal("2") in results and "REQUEST_UNAVAILABLE" in results
    assert (stored(req["id"]).status, stored(req["id"]).matched_quantity) == ("MATCHED", 2)


def test_fr_cnm_05_matched_must_equal_the_ledger_sum_at_commit(client, charity, offer):
    _, h = charity
    req = create(client, h)
    apply(req["id"], offer["id"], "3")
    with pytest.raises(DBAPIError, match="ledger sum"), unit_of_work() as uow:
        uow.session.execute(text("UPDATE request SET matched_quantity = 5 WHERE id = :id"), {"id": req["id"]})
    assert stored(req["id"]).matched_quantity == 3


def test_fr_cnm_05_a_match_id_belongs_to_one_request(client, charity, offer):
    _, h = charity
    one, two = create(client, h), create(client, h)
    mid, _ = apply(one["id"], offer["id"], "1")
    with pytest.raises(ValueError):
        apply(two["id"], offer["id"], "1", match_id=mid)
    with unit_of_work() as uow:  # the ledger API is usable in the caller's transaction
        res = ledger.apply_confirmed_match(uow.session, uuid.UUID(two["id"]), uuid.uuid4(), uuid.UUID(offer["id"]), Decimal("1"), "KG")
    assert res.counted == 1
    login(client, charity[0])  # session still valid
