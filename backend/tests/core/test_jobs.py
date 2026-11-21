"""GR-07 jobs: written in the transaction, run by the worker after commit, retried, never lost."""

from __future__ import annotations

import threading
from datetime import timedelta

import pytest
from sqlalchemy import select

from app.core.db import new_session, unit_of_work
from app.core.jobs import Job, JobStatus, claim_next_job, dispatch_once, enqueue_job, job_handler, run_job
from app.core.jobs.scheduler import SchedulerLeader, registered_tasks

CALLS: list[dict] = []


@job_handler("test.record")
def _record(uow, payload):  # noqa: ANN001
    CALLS.append(payload)


@job_handler("test.fail")
def _fail(uow, payload):  # noqa: ANN001
    raise ValueError("boom")


@pytest.fixture(autouse=True)
def _reset_calls():
    CALLS.clear()


def _job(job_id):  # noqa: ANN001, ANN202
    with new_session() as s:
        return s.get(Job, job_id)


def test_gr_07_worker_picks_up_job_row_after_commit():
    with unit_of_work() as uow:
        job = enqueue_job(uow.session, "test.record", {"n": 1})
    assert dispatch_once() is True
    assert CALLS == [{"n": 1}]
    done = _job(job.id)
    assert done.status == JobStatus.DONE and done.finished_at is not None and done.attempts == 1
    assert dispatch_once() is False


def test_gr_07_rolled_back_transaction_leaves_no_job():
    with pytest.raises(RuntimeError):
        with unit_of_work() as uow:
            enqueue_job(uow.session, "test.record", {"n": 2})
            raise RuntimeError("business rule failed")
    assert dispatch_once() is False and CALLS == []


def test_gr_07_uncommitted_job_is_invisible_to_the_worker():
    s = new_session()
    try:
        enqueue_job(s, "test.record", {"n": 3})
        s.flush()  # written but not committed
        assert claim_next_job() is None
    finally:
        s.rollback()
        s.close()


def test_gr_07_failure_retries_with_backoff_then_fails(fixed_clock, monkeypatch):
    from app.core.config import get_config

    monkeypatch.setattr(get_config(), "job_max_attempts", 2)
    with unit_of_work() as uow:
        job = enqueue_job(uow.session, "test.fail")
    assert dispatch_once() is True
    first = _job(job.id)
    assert first.status == JobStatus.PENDING and first.attempts == 1 and "boom" in first.last_error
    assert first.run_after > fixed_clock.now()
    assert dispatch_once() is False  # not due yet
    fixed_clock.advance(minutes=1)
    assert dispatch_once() is True
    final = _job(job.id)
    assert final.status == JobStatus.FAILED and final.attempts == 2 and final.finished_at is not None


def test_gr_07_expired_lease_is_reclaimed(fixed_clock):
    """A worker that crashed mid-job leaves RUNNING + lease; after the lease another worker reruns it."""
    with unit_of_work() as uow:
        job = enqueue_job(uow.session, "test.record", {"n": 4})
    assert claim_next_job(lease_seconds=60) == job.id  # "crashes" here
    assert claim_next_job(lease_seconds=60) is None
    fixed_clock.advance(seconds=61)
    assert claim_next_job(lease_seconds=60) == job.id
    run_job(job.id)
    assert _job(job.id).status == JobStatus.DONE and CALLS == [{"n": 4}]


def test_gr_07_two_workers_never_claim_the_same_job():
    with unit_of_work() as uow:
        for i in range(6):
            enqueue_job(uow.session, "test.record", {"n": i})
    claimed: list = []
    lock = threading.Lock()

    def worker() -> None:
        while (job_id := claim_next_job()) is not None:
            with lock:
                claimed.append(job_id)

    threads = [threading.Thread(target=worker) for _ in range(3)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert len(claimed) == len(set(claimed)) == 6


def test_gr_07_unknown_kind_fails_without_crashing():
    with unit_of_work() as uow:
        job = enqueue_job(uow.session, "test.nobody-handles-this")
    assert dispatch_once() is True
    assert _job(job.id).status == JobStatus.FAILED


def test_scheduler_has_minutely_task_and_single_leader():
    assert "noop_minutely" in registered_tasks()
    a, b = SchedulerLeader(), SchedulerLeader()
    try:
        assert a.try_lead() is True
        assert b.try_lead() is False
        a.stop()
        assert b.try_lead() is True
    finally:
        a.stop()
        b.stop()


def test_job_delay_respected(fixed_clock):
    with unit_of_work() as uow:
        enqueue_job(uow.session, "test.record", {"n": 5}, delay=timedelta(minutes=10))
    assert dispatch_once() is False
    fixed_clock.advance(minutes=10)
    assert dispatch_once() is True
    with new_session() as s:
        assert s.execute(select(Job.status)).scalar_one() == JobStatus.DONE
