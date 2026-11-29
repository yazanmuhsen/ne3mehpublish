"""BR-AIDIE-06: every value the AI proposes is checked here; nothing is guessed (FR-AIDIE-02).

- name trimmed and cut to 100; fewer than 2 characters → the item is dropped;
- quantity per Part I §5 (> 0, ≤ 100000, ≤ 2 decimals, whole for pieces/boxes), never rounded;
- unit and category only from the fixed lists;
- expiry only as a complete calendar date, and only for food or an empty category;
- notes cut to 500;
- a field the AI marks ambiguous stays empty.

Hints (SD §11.3, C3): a kept value → AI_FILLED; a field marked ambiguous, or a value that failed its
check → AMBIGUOUS (C8: the text said something, but nothing usable); nothing said → NOT_STATED.
Availability, location, windows and handling are never taken from the AI (the result has none).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date
from decimal import Decimal, InvalidOperation
from enum import StrEnum

from app.core.ai.interface import ExtractedItem, ExtractResult
from app.modules.dcm.models import FOOD_CATEGORIES, WHOLE_UNITS, Category, Unit
from app.modules.dcm.rules import _decimals

MAX_DRAFTS = 10
AI_FIELDS = ("item_name", "quantity", "unit", "category", "expiry_date", "notes")
_ISO_DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


class Hint(StrEnum):
    AI_FILLED = "AI_FILLED"
    AMBIGUOUS = "AMBIGUOUS"
    NOT_STATED = "NOT_STATED"


@dataclass(frozen=True)
class ValidItem:
    item_name: str | None
    quantity: Decimal | None
    unit: str | None
    category: str | None
    expiry_date: date | None
    notes: str | None
    hints: dict[str, Hint]


@dataclass(frozen=True)
class Validated:
    items: tuple[ValidItem, ...]  # at most 10, in order of appearance
    more_items_found: bool


def _quantity(raw: object, unit: str | None) -> Decimal | None:
    if raw is None or isinstance(raw, bool):
        return None
    try:
        q = Decimal(str(raw))
    except (InvalidOperation, ValueError):
        return None
    if not q.is_finite() or _decimals(q) > 2 or not Decimal(0) < q <= Decimal(100000):
        return None
    if unit in WHOLE_UNITS and _decimals(q) > 0:
        return None  # never rounded
    return q


def _date(raw: object) -> date | None:
    if not isinstance(raw, str) or not _ISO_DATE.match(raw.strip()):
        return None  # relative dates ("tomorrow") and partial dates are refused
    try:
        return date.fromisoformat(raw.strip())
    except ValueError:
        return None


def validate_item(item: ExtractedItem) -> ValidItem | None:
    """One item, or None when its name is shorter than 2 characters (dropped)."""
    ambiguous = {f for f in item.ambiguous_fields if f in AI_FIELDS}
    hints: dict[str, Hint] = {}

    def take(field: str, raw: object, value: object) -> object:
        stated = raw is not None and not (isinstance(raw, str) and not raw.strip())
        if field in ambiguous:
            hints[field] = Hint.AMBIGUOUS
            return None
        if not stated:
            hints[field] = Hint.NOT_STATED
            return None
        if value is None:
            hints[field] = Hint.AMBIGUOUS  # stated, but not a usable value (C8)
            return None
        hints[field] = Hint.AI_FILLED
        return value

    name_text = (item.name or "").strip()[:100] if isinstance(item.name, str) else ""
    if "item_name" not in ambiguous and len(name_text) < 2:
        return None  # BR-AIDIE-06: dropped
    name = take("item_name", item.name, name_text or None)
    unit = take("unit", item.unit, item.unit if item.unit in {u.value for u in Unit} else None)
    category = take("category", item.category, item.category if item.category in {c.value for c in Category} else None)
    quantity = take("quantity", item.quantity, _quantity(item.quantity, unit))  # type: ignore[arg-type]
    expiry_value = _date(item.expiry_date)
    if expiry_value is not None and category is not None and category not in FOOD_CATEGORIES:
        expiry_value = None  # kept only for food or an empty category
        hints["expiry_date"] = Hint.NOT_STATED
        expiry = None
    else:
        expiry = take("expiry_date", item.expiry_date, expiry_value)
    notes_text = item.notes.strip()[:500] if isinstance(item.notes, str) else None
    notes = take("notes", item.notes, notes_text or None)
    return ValidItem(item_name=name, quantity=quantity, unit=unit, category=category,  # type: ignore[arg-type]
                     expiry_date=expiry, notes=notes, hints=hints)  # type: ignore[arg-type]


def validate_items(result: ExtractResult) -> Validated:
    """FR-AIDIE-02: the valid items in order; the 11th valid item sets more_items_found."""
    valid = [v for v in (validate_item(i) for i in result.items) if v is not None]
    return Validated(items=tuple(valid[:MAX_DRAFTS]), more_items_found=len(valid) > MAX_DRAFTS)
