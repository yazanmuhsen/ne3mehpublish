"""Pure matching math (FR-AIDM-02/03): no database, no AI. The backend computes every number here.

- distance: haversine between the two pins, half-up to 2 decimals;
- overlap: same-date window pairs, ended windows ignored, windows in progress counted in full (C8);
- components half-up to 4 decimals, score half-up to 2 (AC-AIDM-117).
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import date, datetime, time
from decimal import ROUND_HALF_UP, Decimal

from app.core.clock import amman_to_utc

FOUR = Decimal("0.0001")
TWO = Decimal("0.01")
ONE = Decimal(1)
HALF = Decimal("0.5")
ZERO = Decimal(0)
EARTH_RADIUS_KM = 6371.0
URGENCY_VALUE = {"LOW": ZERO, "MEDIUM": HALF, "HIGH": ONE}
DEFERRED_WAITS_MIN = (5, 10, 20, 40, 60)  # BR-AIDM-30 global wait steps


def q4(v: Decimal) -> Decimal:
    return Decimal(v).quantize(FOUR, rounding=ROUND_HALF_UP)


def q2(v: Decimal) -> Decimal:
    return Decimal(v).quantize(TWO, rounding=ROUND_HALF_UP)


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> Decimal:
    """Great-circle distance between two pins, 2 decimals (FR-AIDM-02)."""
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    d = 2 * EARTH_RADIUS_KM * math.asin(min(1.0, math.sqrt(a)))
    return q2(Decimal(repr(d)))


def bounding_box(lat: float, lon: float, max_km: int) -> tuple[float, float, float, float]:
    """A box that contains every pin within max_km (a cheap SQL prefilter before haversine)."""
    dlat = max_km / 111.0 + 0.01
    cos = max(math.cos(math.radians(lat)), 0.01)
    dlon = min(max_km / (111.0 * cos) + 0.01, 180.0)
    return lat - dlat, lat + dlat, lon - dlon, lon + dlon


def approx_km(distance: Decimal) -> int:
    """C6: whole km for display; under 1 km → 0 ("less than 1 km")."""
    if distance < ONE:
        return 0
    return int(Decimal(distance).quantize(ONE, rounding=ROUND_HALF_UP))


# ---- windows -----------------------------------------------------------------------------------------


@dataclass(frozen=True)
class Window:
    day: date
    start: time
    end: time

    def end_utc(self) -> datetime:
        return amman_to_utc(self.day, self.end)


@dataclass(frozen=True)
class Overlap:
    day: date
    start: time
    end: time
    minutes: int


def _minutes(t: time) -> int:
    return t.hour * 60 + t.minute


def overlaps(offer_windows: list[Window], request_windows: list[Window], now: datetime, min_minutes: int) -> list[Overlap]:
    """Qualifying overlaps (≥ min_minutes) of same-date windows whose ends are after now (C8)."""
    live_o = [w for w in offer_windows if w.end_utc() > now]
    live_r = [w for w in request_windows if w.end_utc() > now]
    found: list[Overlap] = []
    for o in live_o:
        for r in live_r:
            if o.day != r.day:
                continue
            start, end = max(o.start, r.start), min(o.end, r.end)
            minutes = _minutes(end) - _minutes(start)
            if minutes >= min_minutes:
                found.append(Overlap(o.day, start, end, minutes))
    return found


def best_overlap(found: list[Overlap]) -> Overlap:
    """The longest overlap; ties → earliest date, then earliest start."""
    return sorted(found, key=lambda x: (-x.minutes, x.day, x.start))[0]


def viable_until(found: list[Overlap]) -> datetime:
    """The latest qualifying overlap end, as a UTC instant (FR-AIDM-02)."""
    return max(amman_to_utc(x.day, x.end) for x in found)


# ---- components --------------------------------------------------------------------------------------


def handling_ok(required: dict[str, bool], answered: dict[str, bool | None]) -> bool:
    """Every required handling condition answered Yes (an unanswered one counts as No)."""
    return all(answered.get(k) is True for k, need in required.items() if need)


def quantity_component(offer_qty: Decimal, offer_unit: str, remaining: Decimal, request_unit: str) -> tuple[Decimal, str]:
    """Q and its flag. Same unit: min(O, R) ÷ R (PARTIAL / FULL / OVERSIZED); different unit: 0."""
    if offer_unit != request_unit:
        return ZERO, "DIFFERENT_UNIT"
    o, r = Decimal(offer_qty), Decimal(remaining)
    fit = "PARTIAL" if o < r else ("FULL" if o == r else "OVERSIZED")
    return q4(min(o, r) / r), fit


def location_component(distance: Decimal, near_km: int, max_km: int) -> Decimal:
    """L: 1 up to the near distance, linear to 0 at the maximum."""
    d = Decimal(distance)
    if d <= near_km:
        return ONE
    if d >= max_km:
        return ZERO
    return q4((Decimal(max_km) - d) / (Decimal(max_km) - Decimal(near_km)))


def urgency_component(urgency: str) -> Decimal:
    return URGENCY_VALUE[urgency]


@dataclass(frozen=True)
class Weights:
    s: int
    q: int
    l: int  # noqa: E741
    a: int
    u: int

    @classmethod
    def of(cls, settings: object) -> Weights:
        return cls(settings.weight_s, settings.weight_q, settings.weight_l, settings.weight_a, settings.weight_u)  # type: ignore[attr-defined]


@dataclass(frozen=True)
class Components:
    s: Decimal
    q: Decimal
    l: Decimal  # noqa: E741
    a: Decimal
    u: Decimal

    def with_s(self, s: Decimal) -> Components:
        return Components(q4(s), self.q, self.l, self.a, self.u)


def score(c: Components, w: Weights) -> Decimal:
    """Score = Ws·S + Wq·Q + Wl·L + Wa·A + Wu·U, half-up to 2 decimals (components already 4)."""
    return q2(w.s * c.s + w.q * c.q + w.l * c.l + w.a * c.a + w.u * c.u)


def next_wait_minutes(step: int) -> int:
    return DEFERRED_WAITS_MIN[min(step, len(DEFERRED_WAITS_MIN) - 1)]
