"""Database: engine, sessions, base model, unit of work (GR-06), lock order, GR-08 helpers."""

from __future__ import annotations

import logging
import uuid
from collections.abc import Callable, Iterable, Iterator
from contextlib import contextmanager
from datetime import datetime
from functools import lru_cache
from typing import Any, TypeVar

from sqlalchemy import DateTime, Engine, MetaData, Uuid, create_engine, select, update
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker

from app.core.clock import utcnow
from app.core.config import get_config
from app.core.errors import AppError

log = logging.getLogger("ne3meh.db")

NAMING_CONVENTION = {
    "ix": "ix_%(table_name)s_%(column_0_N_name)s",
    "uq": "uq_%(table_name)s_%(column_0_N_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=NAMING_CONVENTION)
    type_annotation_map = {datetime: DateTime(timezone=True), uuid.UUID: Uuid}


class UuidPk:
    """GR-04: UUID ids."""

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)


class CreatedAt:
    created_at: Mapped[datetime] = mapped_column(default=lambda: utcnow())


class Versioned:
    """GR-08: edits carry expected_version; every successful edit bumps it."""

    version: Mapped[int] = mapped_column(default=1)


# ---- engine and sessions ------------------------------------------------------------------


@lru_cache
def get_engine() -> Engine:
    # hide_parameters: a failed statement is logged without its values (they hold personal data
    # and password hashes).
    return create_engine(get_config().effective_database_url, pool_pre_ping=True, hide_parameters=True)


@lru_cache
def _session_factory() -> sessionmaker[Session]:
    return sessionmaker(bind=get_engine(), expire_on_commit=False)


def new_session() -> Session:
    return _session_factory()()


def get_session() -> Iterator[Session]:
    """FastAPI dependency: one session per request, closed afterwards (rolls back if open)."""
    session = new_session()
    try:
        yield session
    finally:
        session.close()


# ---- unit of work (GR-06, GR-07) -------------------------------------------------------------


class UnitOfWork:
    """One transaction. Everything inside commits fully or not at all (NFR-REL-04).

    after_commit callbacks run only once the commit succeeded (GR-07); their failures are logged
    and never undo the change. on_rollback callbacks clean up side effects such as stored bytes.
    """

    def __init__(self, session: Session) -> None:
        self.session = session
        self._after_commit: list[Callable[[], None]] = []
        self._on_rollback: list[Callable[[], None]] = []

    def after_commit(self, fn: Callable[[], None]) -> None:
        self._after_commit.append(fn)

    def on_rollback(self, fn: Callable[[], None]) -> None:
        self._on_rollback.append(fn)

    def _run(self, callbacks: list[Callable[[], None]], phase: str) -> None:
        for fn in callbacks:
            try:
                fn()
            except Exception:  # noqa: BLE001 — a callback must never break the caller
                log.exception("%s callback failed", phase)


@contextmanager
def unit_of_work(session: Session | None = None) -> Iterator[UnitOfWork]:
    own = session is None
    s = session or new_session()
    uow = UnitOfWork(s)
    try:
        yield uow
        s.commit()
    except BaseException:
        s.rollback()
        uow._run(uow._on_rollback, "on_rollback")
        raise
    finally:
        s.info.pop(_LOCK_KEY, None)
        s.info.pop(_HELD_KEY, None)
        if own:
            s.close()
    uow._run(uow._after_commit, "after_commit")


# ---- lock order (GR-06) ---------------------------------------------------------------------

# account -> offer -> request -> match -> other rows by ascending id.
LOCK_RANK: dict[str, int] = {"account": 0, "offer": 1, "request": 2, "donation_match": 3}
_OTHER_RANK = 4
_LOCK_KEY = "ne3meh_last_lock"
_HELD_KEY = "ne3meh_held_locks"

M = TypeVar("M", bound=Base)


def _lock_key(model: type[Base], row_id: uuid.UUID | int) -> tuple[int, str]:
    # Canonical UUID strings sort in the same order as the UUIDs; the string form also lets
    # single-row tables with integer ids (settings, ED-19) take part in one total order.
    return (LOCK_RANK.get(model.__tablename__, _OTHER_RANK), str(row_id))


def lock_in_order(
    session: Session, targets: Iterable[tuple[type[Base], uuid.UUID | int]]
) -> dict[tuple[type[Base], uuid.UUID | int], Any]:
    """SELECT … FOR UPDATE every target, in GR-06 order. Missing rows map to None.

    Lock everything a transaction needs in one call, or in several calls that keep the order;
    asking for a row that sorts before one already locked in this transaction raises, because
    that is how deadlocks between modules start.
    """
    ordered = sorted(set(targets), key=lambda t: _lock_key(*t))
    held: set[tuple[int, str]] = session.info.setdefault(_HELD_KEY, set())
    fresh = [t for t in ordered if _lock_key(*t) not in held]  # re-locking a held row cannot deadlock
    last = session.info.get(_LOCK_KEY)
    if fresh and last is not None and _lock_key(*fresh[0]) < last:
        raise RuntimeError(f"lock order violated: {fresh[0][0].__tablename__} after {last}")
    rows: dict[tuple[type[Base], uuid.UUID | int], Any] = {}
    for model, row_id in ordered:
        stmt = (
            select(model)
            .where(model.id == row_id)  # type: ignore[attr-defined]
            .with_for_update(key_share=True)  # FOR NO KEY UPDATE: exclusive for writers, compatible with FK checks
            .execution_options(populate_existing=True)
        )
        rows[(model, row_id)] = session.execute(stmt).scalar_one_or_none()
        key = _lock_key(model, row_id)
        if key not in held:
            held.add(key)
            session.info[_LOCK_KEY] = max(key, last) if last is not None else key
    return rows


# ---- GR-08 helpers ----------------------------------------------------------------------------


def conditional_update(session: Session, model: type[Base], *where: Any, **values: Any) -> bool:
    """UPDATE … WHERE <expected state>. True if exactly one row changed (this action won)."""
    result = session.execute(update(model).where(*where).values(**values))
    if result.rowcount > 1:  # type: ignore[attr-defined]
        raise RuntimeError("conditional_update matched more than one row")
    return result.rowcount == 1  # type: ignore[attr-defined]


def check_expected_version(entity: Versioned, expected_version: int, changed_code: str) -> None:
    """Stale edit -> 409 <ENTITY>_CHANGED with current_version (GR-08)."""
    if entity.version != expected_version:
        raise AppError(changed_code, current_version=entity.version)
