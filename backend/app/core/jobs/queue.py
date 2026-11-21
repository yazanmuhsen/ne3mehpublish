"""Job queue: enqueue inside the caller's transaction, claim with SKIP LOCKED + lease, dispatch.

Handlers must be idempotent: a job can run twice (crash after the work, before marking DONE).
"""

from __future__ import annotations

import logging
import uuid
from collections.abc import Callable
from datetime import timedelta
from typing import Any

from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.config import get_config
from app.core.db import UnitOfWork, new_session, unit_of_work
from app.core.jobs.models import Job, JobStatus

log = logging.getLogger("ne3meh.jobs")

JobHandler = Callable[[UnitOfWork, dict[str, Any]], None]
_HANDLERS: dict[str, JobHandler] = {}


def job_handler(kind: str) -> Callable[[JobHandler], JobHandler]:
    """Register the handler for one job kind. It runs in its own transaction."""

    def register(fn: JobHandler) -> JobHandler:
        if kind in _HANDLERS:
            raise ValueError(f"job kind {kind!r} already has a handler")
        _HANDLERS[kind] = fn
        return fn

    return register


def enqueue_job(session: Session, kind: str, payload: dict[str, Any] | None = None, *, delay: timedelta | None = None) -> Job:
    """Write a job row in the CURRENT transaction (GR-07): it exists only if the change commits."""
    job = Job(kind=kind, payload=payload or {}, run_after=utcnow() + (delay or timedelta()))
    session.add(job)
    return job


def _backoff(attempts: int) -> timedelta:
    return timedelta(minutes=min(2 ** (attempts - 1), 60))


def claim_next_job(lease_seconds: int | None = None) -> uuid.UUID | None:
    """Claim one due job (PENDING, or RUNNING with an expired lease) and commit the claim."""
    lease = timedelta(seconds=lease_seconds or get_config().job_lease_seconds)
    now = utcnow()
    with unit_of_work() as uow:
        job = uow.session.execute(
            select(Job)
            .where(
                or_(
                    (Job.status == JobStatus.PENDING.value) & (Job.run_after <= now),
                    (Job.status == JobStatus.RUNNING.value) & (Job.worker_lease_until < now),
                )
            )
            .order_by(Job.run_after, Job.id)
            .limit(1)
            .with_for_update(skip_locked=True)
        ).scalar_one_or_none()
        if job is None:
            return None
        job.status = JobStatus.RUNNING.value
        job.attempts += 1
        job.worker_lease_until = now + lease
        return job.id


def run_job(job_id: uuid.UUID) -> JobStatus:
    """Run a claimed job's handler in its own transaction, then record the outcome."""
    session = new_session()
    try:
        job = session.get(Job, job_id)
        if job is None:
            return JobStatus.FAILED
        kind, payload, attempts = job.kind, dict(job.payload), job.attempts
        session.rollback()
    finally:
        session.close()

    handler = _HANDLERS.get(kind)
    error: str | None = None
    if handler is None:
        error = f"no handler registered for job kind {kind!r}"
    else:
        try:
            with unit_of_work() as uow:
                handler(uow, payload)
                _finish(uow.session, job_id, JobStatus.DONE, None)
            return JobStatus.DONE
        except Exception as exc:  # noqa: BLE001 — failures retry, never crash the worker
            log.exception("job %s (%s) failed on attempt %s", job_id, kind, attempts)
            error = f"{type(exc).__name__}: {exc}"

    final = attempts >= get_config().job_max_attempts or handler is None
    with unit_of_work() as uow:
        _finish(uow.session, job_id, JobStatus.FAILED if final else JobStatus.PENDING, error, retry_in=_backoff(attempts))
    return JobStatus.FAILED if final else JobStatus.PENDING


def _finish(session: Session, job_id: uuid.UUID, status: JobStatus, error: str | None, retry_in: timedelta | None = None) -> None:
    job = session.get(Job, job_id, with_for_update=True)
    if job is None:
        return
    job.status = status.value
    job.last_error = error
    job.worker_lease_until = None
    if status in (JobStatus.DONE, JobStatus.FAILED):
        job.finished_at = utcnow()
    elif retry_in is not None:
        job.run_after = utcnow() + retry_in


def dispatch_once() -> bool:
    """Claim and run one job. Returns False when nothing was due."""
    job_id = claim_next_job()
    if job_id is None:
        return False
    run_job(job_id)
    return True
