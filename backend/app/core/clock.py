"""GR-05 time: store UTC, calendar logic in Asia/Amman, always this clock (never the device's).

Tests replace the clock with FixedClock via `use_clock()`; that is refused outside ENV=test.
"""

from __future__ import annotations

from datetime import UTC, date, datetime, time, timedelta
from typing import Protocol
from zoneinfo import ZoneInfo

from app.core.config import get_config

AMMAN = ZoneInfo("Asia/Amman")


class Clock(Protocol):
    def now(self) -> datetime:
        """Current instant, timezone-aware UTC."""
        ...


class SystemClock:
    def now(self) -> datetime:
        return datetime.now(UTC)


class FixedClock:
    """Test clock: time moves only when the test moves it (never sleep in tests)."""

    def __init__(self, start: datetime) -> None:
        self._now = _require_aware(start).astimezone(UTC)

    def now(self) -> datetime:
        return self._now

    def set(self, instant: datetime) -> None:
        self._now = _require_aware(instant).astimezone(UTC)

    def advance(self, **delta: float) -> datetime:
        self._now += timedelta(**delta)
        return self._now


_clock: Clock = SystemClock()


def get_clock() -> Clock:
    return _clock


def use_clock(clock: Clock) -> None:
    """Install a test clock. Only allowed when ENV=test."""
    if get_config().env != "test":
        raise RuntimeError("the clock can only be replaced in tests (ENV=test)")
    global _clock
    _clock = clock


def reset_clock() -> None:
    global _clock
    _clock = SystemClock()


# ---- helpers ----------------------------------------------------------------------------


def utcnow() -> datetime:
    return _clock.now()


def to_amman(instant: datetime) -> datetime:
    return _require_aware(instant).astimezone(AMMAN)


def amman_now() -> datetime:
    return to_amman(utcnow())


def amman_today() -> date:
    """Today's calendar date in Asia/Amman — the date every 'not before today' rule uses."""
    return amman_now().date()


def amman_date_of(instant: datetime) -> date:
    return to_amman(instant).date()


def amman_to_utc(day: date, at: time) -> datetime:
    """A local Amman date + time (e.g. a collection window edge) as a UTC instant."""
    if at.tzinfo is not None:
        raise ValueError("pass a naive local time; Asia/Amman is applied here")
    return datetime.combine(day, at, tzinfo=AMMAN).astimezone(UTC)


def _require_aware(instant: datetime) -> datetime:
    if instant.tzinfo is None or instant.utcoffset() is None:
        raise ValueError("naive datetime: every instant must be timezone-aware")
    return instant
