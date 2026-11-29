"""Clock (GR-05), unit of work + lock order + races (GR-06, GR-08), audit (GR-10), AI stub (NFR-REL-05)."""

from __future__ import annotations

import threading
import uuid
from datetime import UTC, date, datetime, time
from decimal import Decimal

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError, IntegrityError

from app.core import clock
from app.core.ai import get_ai
from app.core.ai.interface import AiError, ExplainRequest, ExplanationSource, ExtractRequest, SameTypePair, SSource
from app.core.audit import ActorType, AdminActionLog, write_admin_action, write_status_log
from app.core.auth.models import Account, AccountStatusLog, Role
from app.core.db import conditional_update, lock_in_order, new_session, unit_of_work
from app.core.jobs import Job, enqueue_job
from app.core.settings import PlatformSettings
from tests.conftest import make_account

# ---- clock (GR-05) ---------------------------------------------------------------------------------------


def test_gr_05_amman_date_differs_from_utc_date_near_midnight(fixed_clock):
    fixed_clock.set(datetime(2026, 3, 1, 21, 30, tzinfo=UTC))  # 00:30 on 2 March in Amman (UTC+3)
    assert clock.utcnow().date() == date(2026, 3, 1)
    assert clock.amman_today() == date(2026, 3, 2)


def test_gr_05_local_amman_time_to_utc():
    assert clock.amman_to_utc(date(2026, 7, 1), time(9, 0)) == datetime(2026, 7, 1, 6, 0, tzinfo=UTC)


def test_gr_05_naive_datetimes_refused():
    with pytest.raises(ValueError):
        clock.FixedClock(datetime(2026, 1, 1))


def test_gr_05_test_clock_refused_outside_tests(monkeypatch):
    from app.core.config import get_config

    monkeypatch.setattr(get_config(), "env", "prod")
    with pytest.raises(RuntimeError):
        clock.use_clock(clock.FixedClock(datetime(2026, 1, 1, tzinfo=UTC)))


def test_gr_05_timestamps_stored_from_core_clock(fixed_clock):
    fixed_clock.set(datetime(2030, 1, 2, 3, 4, 5, tzinfo=UTC))
    acc = make_account()
    with new_session() as s:
        assert s.get(Account, acc.id).created_at == datetime(2030, 1, 2, 3, 4, 5, tzinfo=UTC)


# ---- unit of work (GR-06 / NFR-REL-04) -------------------------------------------------------------------


def test_gr_06_multi_record_change_commits_all_or_nothing():
    acc = make_account()
    with pytest.raises(RuntimeError):
        with unit_of_work() as uow:
            uow.session.get(Account, acc.id).name = "Changed Name"
            enqueue_job(uow.session, "test.any")
            uow.session.flush()
            raise RuntimeError("second step failed")
    with new_session() as s:
        assert s.get(Account, acc.id).name == "Test Org"
        assert s.execute(text("SELECT count(*) FROM job")).scalar() == 0


def test_gr_07_after_commit_runs_only_after_success():
    ran: list[str] = []
    with unit_of_work() as uow:
        uow.after_commit(lambda: ran.append("ok"))
        assert ran == []
    assert ran == ["ok"]
    with pytest.raises(RuntimeError):
        with unit_of_work() as uow:
            uow.after_commit(lambda: ran.append("must-not-run"))
            uow.on_rollback(lambda: ran.append("rolled-back"))
            raise RuntimeError
    assert ran == ["ok", "rolled-back"]


def test_gr_07_failing_after_commit_never_undoes_the_change():
    acc = make_account()
    with unit_of_work() as uow:
        uow.session.get(Account, acc.id).name = "Kept Name"
        uow.after_commit(lambda: (_ for _ in ()).throw(RuntimeError("push failed")))
    with new_session() as s:
        assert s.get(Account, acc.id).name == "Kept Name"


def test_gr_06_lock_order_violation_detected():
    acc = make_account()
    with unit_of_work() as uow:
        lock_in_order(uow.session, [(PlatformSettings, 1)])  # an "other" row (rank 4)
        with pytest.raises(RuntimeError, match="lock order violated"):
            lock_in_order(uow.session, [(Account, acc.id)])  # account (rank 0) after it


def test_gr_06_lock_order_sorts_mixed_targets():
    acc = make_account()
    with unit_of_work() as uow:
        rows = lock_in_order(uow.session, [(PlatformSettings, 1), (Job, uuid.uuid4()), (Account, acc.id)])
        assert rows[(Account, acc.id)].id == acc.id and rows[(PlatformSettings, 1)] is not None


def test_gr_08_conditional_update_exactly_one_of_two_concurrent_actions_wins():
    """Two connections change the same row at the same moment; the second sees 0 rows and loses."""
    acc = make_account()
    barrier = threading.Barrier(2)
    results: list[bool] = []
    lock = threading.Lock()

    def act(new_name: str) -> None:
        with unit_of_work() as uow:
            barrier.wait()
            won = conditional_update(uow.session, Account, Account.id == acc.id, Account.version == 1,
                                     name=new_name, version=Account.version + 1)
            with lock:
                results.append(won)

    threads = [threading.Thread(target=act, args=(n,)) for n in ("First Name", "Second Name")]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert sorted(results) == [False, True]
    with new_session() as s:
        assert s.get(Account, acc.id).version == 2


# ---- audit (GR-10) ------------------------------------------------------------------------------------


@pytest.mark.parametrize("table", ["admin_action_log", "account_status_log", "platform_setting_log", "matching_setting_log"])
def test_gr_10_log_tables_are_append_only(table):
    admin = make_account(role=Role.ADMIN)
    with unit_of_work() as uow:
        s = uow.session
        if table == "admin_action_log":
            write_admin_action(s, admin_id=admin.id, action="TEST", target_type="account", target_id=admin.id)
        elif table == "account_status_log":
            write_status_log(s, AccountStatusLog, account_id=admin.id, from_status=None, to_status="APPROVED",
                             event="APPROVED", actor_type=ActorType.SYSTEM, actor_id=None)
        else:
            s.execute(text(f"INSERT INTO {table} (id, settings_version, field_name, old_value, new_value, actor_id, created_at) "
                           "VALUES (gen_random_uuid(), 1, 'x', '1', '2', :a, now())"), {"a": admin.id})
    for stmt in (f"UPDATE {table} SET created_at = now()", f"DELETE FROM {table}", f"TRUNCATE {table} CASCADE"):
        with new_session() as s:
            with pytest.raises(DBAPIError, match="append-only"):
                s.execute(text(stmt))
                s.commit()


def test_gr_10_status_log_actor_rules():
    acc = make_account()
    with pytest.raises(ValueError):
        with unit_of_work() as uow:
            write_status_log(uow.session, AccountStatusLog, account_id=acc.id, from_status=None, to_status="X",
                             event="E", actor_type=ActorType.SYSTEM, actor_id=acc.id)
    with pytest.raises(IntegrityError):  # the database enforces it too
        with unit_of_work() as uow:
            uow.session.add(AccountStatusLog(account_id=acc.id, to_status="X", event="E", actor_type="ADMIN", actor_id=None))


def test_fr_am_04_admin_action_written_in_same_transaction():
    admin = make_account(role=Role.ADMIN)
    with pytest.raises(RuntimeError):
        with unit_of_work() as uow:
            write_admin_action(uow.session, admin_id=admin.id, action="SUSPEND", target_type="account", target_id=None, reason="r")
            raise RuntimeError("the admin write failed")
    with new_session() as s:
        assert s.query(AdminActionLog).count() == 0


# ---- AI stub (NFR-REL-05) -----------------------------------------------------------------------------


def test_nfr_rel_05_stub_extract_ai_unavailable():
    with pytest.raises(AiError) as exc:
        get_ai().extract(ExtractRequest("2 kg rice", ("COOKED_FOOD",), ("KG",)))
    assert exc.value.code == "AI_UNAVAILABLE"


def test_nfr_rel_05_stub_same_type_is_the_ai_down():
    """2.5 brief C2: the stub behaves as an unavailable AI; matching then proposes at S = 0.5 (FALLBACK)."""
    pairs = [SameTypePair("p1", "PACKAGED_FOOD", "rice", "rice"), SameTypePair("p2", "CLOTHING", "shirts", "coats")]
    with pytest.raises(AiError) as exc:
        get_ai().same_type(pairs)
    assert exc.value.code == "AI_UNAVAILABLE"


def test_nfr_rel_05_stub_explain_template():
    e = get_ai().explain(ExplainRequest({"S": Decimal("0.5")}, {"S": 30}, ("FALLBACK",)))
    assert e.source == ExplanationSource.TEMPLATE and e.text_en is None and e.text_ar is None
