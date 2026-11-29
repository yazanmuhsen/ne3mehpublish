"""BR-DCM-09 transitions T1–T14 as service functions (FR-DCM-05, GR-10). Every other move is refused."""

from __future__ import annotations

import uuid
from datetime import date, time
from decimal import Decimal

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.audit import ActorType
from app.core.auth.models import Role
from app.core.db import get_engine, new_session, unit_of_work
from app.core.errors import AppError
from app.modules.dcm import rules, transitions as T
from app.modules.dcm.models import Offer, OfferStatusLog, OfferWindow
from app.modules.dcm.rules import OfferData, WindowData
from tests.conftest import make_account
from tests.dcm.conftest import draft_source, TODAY, create


def _offer(offer_id) -> Offer:  # noqa: ANN001
    with new_session() as s:
        return s.get(Offer, uuid.UUID(str(offer_id)))


def _events(offer_id) -> list[tuple[str | None, str, str, str]]:  # noqa: ANN001
    with new_session() as s:
        return [(x.from_status, x.to_status, x.event, x.actor_type) for x in s.execute(
            select(OfferStatusLog).where(OfferStatusLog.offer_id == uuid.UUID(str(offer_id))).order_by(OfferStatusLog.created_at, OfferStatusLog.id)
        ).scalars()]


def _do(fn, *args, **kwargs):  # noqa: ANN001, ANN002, ANN003, ANN202
    with unit_of_work() as uow:
        return fn(uow.session, *args, **kwargs)


def _refused(fn, *args, **kwargs) -> str:  # noqa: ANN001, ANN002, ANN003
    with pytest.raises(AppError) as e, unit_of_work() as uow:
        fn(uow.session, *args, **kwargs)
    assert e.value.code == "INVALID_STATUS"
    return e.value.extra["current_status"]


def _draft_data(**over) -> OfferData:  # noqa: ANN003
    base = dict(item_name="Bread", category="OTHER", quantity=Decimal("5"), unit="KG", availability_start=TODAY,
                availability_end=date(2026, 11, 23), pickup_address_text="Amman", pickup_latitude=31.9, pickup_longitude=35.9,
                windows=(WindowData(date(2026, 11, 22), time(10), time(11)),))
    base.update(over)
    return OfferData(**base)


def test_br_dcm_09_t5_t8_t11_happy_path(client, donor, fixed_clock):
    acc, h = donor
    charity = make_account()
    o = create(client, h)
    fixed_clock.advance(seconds=1)
    assert _do(T.mark_matched, uuid.UUID(o["id"]), charity.id) is True  # T5
    fixed_clock.advance(seconds=1)
    _do(T.mark_collected, uuid.UUID(o["id"]), acc.id)  # T8
    fixed_clock.advance(seconds=1)
    _do(T.mark_completed, uuid.UUID(o["id"]), ActorType.ORGANIZATION, charity.id)  # T11
    assert _offer(o["id"]).status == "COMPLETED"
    assert _events(o["id"]) == [(None, "AVAILABLE", "CREATED", "ORGANIZATION"), ("AVAILABLE", "MATCHED", "MATCHED", "ORGANIZATION"),
                                ("MATCHED", "COLLECTED", "COLLECTED", "ORGANIZATION"), ("COLLECTED", "COMPLETED", "COMPLETED", "ORGANIZATION")]


def test_br_dcm_09_t10_t12_t13_t14_review_paths(client, donor):
    acc, h = donor
    admin = make_account(role=Role.ADMIN)
    a, b, c = (create(client, h) for _ in range(3))
    for o in (a, b, c):
        _do(T.mark_matched, uuid.UUID(o["id"]), acc.id)
    _do(T.mark_under_review, uuid.UUID(a["id"]), ActorType.SYSTEM, None)  # T10 (time limit)
    _do(T.mark_collected, uuid.UUID(b["id"]), acc.id)
    _do(T.mark_under_review, uuid.UUID(b["id"]), ActorType.ADMIN, admin.id, "Report #4")  # T12 (administrator, reason)
    _do(T.mark_completed, uuid.UUID(a["id"]), ActorType.SYSTEM, None)  # T13 (no conflict)
    _do(T.cancel_under_review, uuid.UUID(b["id"]), admin.id, "Failed collection")  # T14
    assert (_offer(a["id"]).status, _offer(b["id"]).status) == ("COMPLETED", "CANCELLED")
    assert ("UNDER_REVIEW", "CANCELLED", "CANCELLED", "ADMIN") in _events(b["id"])
    with pytest.raises(AppError) as e, unit_of_work() as uow:  # D-25: an administrator needs a reason
        T.mark_under_review(uow.session, uuid.UUID(c["id"]), ActorType.ADMIN, admin.id, "  ")
    assert e.value.code == "VALIDATION_ERROR"


def test_br_dcm_09_other_moves_refused(client, donor):
    acc, h = donor
    o = create(client, h)
    oid = uuid.UUID(o["id"])
    assert _refused(T.mark_collected, oid, acc.id) == "AVAILABLE"  # AVAILABLE → COLLECTED
    assert _refused(T.mark_completed, oid, ActorType.ORGANIZATION, acc.id) == "AVAILABLE"
    _do(T.mark_matched, oid, acc.id)
    assert _do(T.mark_matched, oid, acc.id) is False  # MATCHED → MATCHED: lost
    _do(T.mark_collected, oid, acc.id)
    with pytest.raises(AppError) as e, unit_of_work() as uow:  # Collected → Cancelled (DR example)
        T.cancel_by_donor(uow.session, T.lock_offer(uow.session, oid), acc.id, None)
    assert e.value.extra["current_status"] == "COLLECTED"
    _do(T.mark_under_review, oid, ActorType.SYSTEM, None)
    assert _do(T.mark_matched, oid, acc.id) is False  # Under Review → Matched
    _do(T.mark_completed, oid, ActorType.SYSTEM, None)
    for fn, args in ((T.mark_collected, (oid, acc.id)), (T.mark_under_review, (oid, ActorType.SYSTEM, None)),
                     (T.cancel_under_review, (oid, acc.id, "x"))):
        assert _refused(fn, *args) == "COMPLETED"  # nothing leaves a final status


def test_br_dcm_09_t7_expire_records_once_and_t5_refuses_expired(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    oid = uuid.UUID(o["id"])
    fixed_clock.advance(days=3)
    assert _do(T.mark_matched, oid, acc.id) is False  # effectively EXPIRED (AC-DCM-40)
    with unit_of_work() as uow:
        assert T.expire(uow.session, T.lock_offer(uow.session, oid)) is True
    with unit_of_work() as uow:
        assert T.expire(uow.session, T.lock_offer(uow.session, oid)) is False
    assert _events(oid)[-1] == ("AVAILABLE", "EXPIRED", "EXPIRED", "SYSTEM")


def test_br_dcm_09_t2_t3_t4_drafts(client, donor):
    acc, _ = donor
    with unit_of_work() as uow:  # T2: incomplete data is fine while DRAFT, and it is not logged
        draft = T.create_draft(uow.session, acc.id, OfferData(item_name="Rice", windows=()), draft_source(uow.session, acc.id))
        draft_id = draft.id
    assert _offer(draft_id).status == "DRAFT" and _offer(draft_id).origin == "AI" and _events(draft_id) == []
    with pytest.raises(AppError) as e, unit_of_work() as uow:  # T3 only with every creation rule passing
        T.confirm_draft(uow.session, acc.id, draft_id, OfferData(item_name="Rice"), 1)
    assert e.value.code == "VALIDATION_ERROR"
    with pytest.raises(AppError) as e, unit_of_work() as uow:
        T.confirm_draft(uow.session, acc.id, draft_id, _draft_data(), 7)
    assert e.value.code == "OFFER_CHANGED"
    _do(T.confirm_draft, acc.id, draft_id, _draft_data(), 1)
    assert _offer(draft_id).status == "AVAILABLE" and _events(draft_id) == [("DRAFT", "AVAILABLE", "CONFIRMED_FROM_DRAFT", "ORGANIZATION")]
    with unit_of_work() as uow:
        other = T.create_draft(uow.session, acc.id, _draft_data(), draft_source(uow.session, acc.id)).id
    with pytest.raises(AppError) as e, unit_of_work() as uow:  # another account's Draft → NOT_FOUND
        T.delete_draft(uow.session, uuid.uuid4(), other)
    assert e.value.code == "NOT_FOUND"
    _do(T.delete_draft, acc.id, other)  # T4 (GR-11 allows deleting Drafts)
    with new_session() as s:
        assert s.get(Offer, other) is None
        assert s.execute(select(OfferWindow).where(OfferWindow.offer_id == other)).first() is None
    assert _refused(T.delete_draft, acc.id, draft_id) == "AVAILABLE"  # only Drafts are deleted


def test_fr_dcm_05_validate_offer_for_publish_is_exposed(fixed_clock):
    clean = rules.validate_offer_for_publish(_draft_data(item_name="  Bread ", notes="  "))
    assert clean.item_name == "Bread" and clean.notes is None
    with pytest.raises(AppError) as e:
        rules.validate_offer_for_publish(_draft_data(quantity=Decimal("0")))
    assert [f.as_dict() for f in e.value.fields] == [{"field": "quantity", "code": "VALUE_OUT_OF_RANGE"}]


def test_gr_10_offer_logs_are_append_only(client, donor):
    _, h = donor
    o = create(client, h)
    client.patch(f"/api/v1/offers/{o['id']}", headers=h, json={"expected_version": 1, "notes": "an edit record"})
    for sql in ("UPDATE offer_status_log SET reason = 'x'", "DELETE FROM offer_status_log",
                "UPDATE offer_edit SET kind = 'EDIT'", "DELETE FROM offer_edit_change"):
        with pytest.raises(DBAPIError), get_engine().begin() as conn:
            conn.execute(text(sql))


def test_sd_6_offer_checks_in_the_database(client, donor):
    acc, h = donor
    o = create(client, h)
    for sql in (f"UPDATE offer SET quantity = 2.5 WHERE id = '{o['id']}'",  # whole pieces
                f"UPDATE offer SET expiry_date = NULL WHERE id = '{o['id']}'",  # food expiry
                f"UPDATE offer SET status = 'DRAFT' WHERE id = '{o['id']}'",  # Draft only for AI
                f"UPDATE offer SET item_name = NULL WHERE id = '{o['id']}'"):  # complete when live
        with pytest.raises(DBAPIError), get_engine().begin() as conn:
            conn.execute(text(sql))
