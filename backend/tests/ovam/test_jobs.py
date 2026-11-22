"""Module 2.1 background work (brief §7) and the exposed active-account rule (brief §9, SR-08)."""

from __future__ import annotations

from datetime import timedelta

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import func, select

from app.core.auth.models import Account, AccountStatus, AuthSession, Role
from app.core.clock import utcnow
from app.core.db import new_session, unit_of_work
from app.core.jobs import enqueue_job
from app.core.jobs.models import Job, JobStatus
from app.core.jobs.scheduler import registered_tasks
from app.modules.ovam.jobs import housekeeping, purge
from app.modules.ovam.models import PasswordResetToken, RateLimitCounter
from app.modules.ovam.service import account_is_active, active_account_clause
from tests.conftest import login, make_account, set_status


def _count(model) -> int:  # noqa: ANN001
    with new_session() as s:
        return s.execute(select(func.count()).select_from(model)).scalar_one()


def test_housekeeping_registered_daily_at_2_amman():
    task = registered_tasks()["ovam_housekeeping_daily"]
    assert isinstance(task.trigger, CronTrigger)
    assert str(task.trigger.timezone) == "Asia/Amman"
    fields = {f.name: str(f) for f in task.trigger.fields}
    assert fields["hour"] == "2" and fields["minute"] == "0"


def test_housekeeping_purges_sessions_only_after_the_idle_limit(client, fixed_clock):
    active, idle, ended = make_account(), make_account(), make_account()
    h_active = login(client, active)
    login(client, idle)
    h_ended = login(client, ended)
    client.post("/api/v1/auth/logout", headers=h_ended)

    fixed_clock.advance(minutes=29)
    assert client.get("/api/v1/me", headers=h_active).status_code == 200
    housekeeping()
    assert _count(AuthSession) == 3  # nothing older than 30 minutes yet

    fixed_clock.advance(minutes=2)  # idle and ended sessions are now 31 minutes old; active one 2
    housekeeping()
    with new_session() as s:
        left = list(s.execute(select(AuthSession.account_id)).scalars())
    assert left == [active.id]
    assert client.get("/api/v1/me", headers=h_active).status_code == 200


def test_ac_ovam_38_suspended_app_still_told_after_housekeeping_within_idle_limit(client, fixed_clock):
    acc = make_account()
    h = login(client, acc)
    set_status(acc.id, AccountStatus.SUSPENDED)
    assert client.get("/api/v1/me", headers=h).json()["error"]["code"] == "ACCOUNT_SUSPENDED"
    fixed_clock.advance(minutes=10)
    housekeeping()
    assert client.get("/api/v1/me", headers=h).json()["error"]["code"] == "ACCOUNT_SUSPENDED"


def test_housekeeping_purges_used_invalidated_and_expired_reset_tokens(client, fixed_clock):
    a, b = make_account(), make_account()
    client.post("/api/v1/auth/password-reset/request", json={"email": a.email})
    client.post("/api/v1/auth/password-reset/request", json={"email": a.email})  # invalidates the first
    client.post("/api/v1/auth/password-reset/request", json={"email": b.email})
    assert _count(PasswordResetToken) == 3
    housekeeping()
    assert _count(PasswordResetToken) == 2  # the invalidated one
    fixed_clock.advance(minutes=60, seconds=1)  # password_reset_validity_minutes = 60
    housekeeping()
    assert _count(PasswordResetToken) == 0


def test_housekeeping_purges_rate_limit_windows_older_than_one_hour(fixed_clock):
    now = utcnow()
    with unit_of_work() as uow:
        uow.session.add_all([
            RateLimitCounter(key="ip:a", window_start=now - timedelta(minutes=61), count=3),
            RateLimitCounter(key="ip:a", window_start=now - timedelta(minutes=59), count=3),
        ])
    housekeeping()
    with new_session() as s:
        assert [r.window_start for r in s.execute(select(RateLimitCounter)).scalars()] == [now - timedelta(minutes=59)]


def test_housekeeping_purges_finished_jobs_older_than_30_days(fixed_clock):
    now = utcnow()
    with unit_of_work() as uow:
        old_done = enqueue_job(uow.session, "test.old")
        old_failed = enqueue_job(uow.session, "test.failed")
        recent = enqueue_job(uow.session, "test.recent")
        pending = enqueue_job(uow.session, "test.pending")
        uow.session.flush()
        for job, status, age in ((old_done, JobStatus.DONE, 31), (old_failed, JobStatus.FAILED, 31), (recent, JobStatus.DONE, 29)):
            job.status, job.finished_at = status.value, now - timedelta(days=age)
        pending_id, recent_id = pending.id, recent.id
    housekeeping()
    with new_session() as s:
        assert sorted(map(str, s.execute(select(Job.id)).scalars())) == sorted(map(str, (pending_id, recent_id)))


def test_housekeeping_keeps_business_records(client):
    acc = make_account()
    login(client, acc)
    with unit_of_work() as uow:
        result = purge(uow.session)
    assert result.sessions == 0 and _count(Account) == 1


def test_sr_08_active_account_rule():
    approved = make_account()
    others = [make_account(status=s) for s in (AccountStatus.PENDING, AccountStatus.REJECTED,
                                                AccountStatus.SUSPENDED, AccountStatus.DEACTIVATED)]
    admin = make_account(role=Role.ADMIN)
    with new_session() as s:
        assert account_is_active(s.get(Account, approved.id))
        assert not any(account_is_active(s.get(Account, o.id)) for o in others)
        assert not account_is_active(s.get(Account, admin.id)) and not account_is_active(None)
        active_ids = list(s.execute(select(Account.id).where(active_account_clause())).scalars())
    assert active_ids == [approved.id]
