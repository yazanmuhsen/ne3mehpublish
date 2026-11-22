"""BR-OVAM-04 field rules → field codes (module 2.1 §5), and the codes this module adds."""

from __future__ import annotations

import re
from typing import Any

from app.core.errors import AppError, ErrorCode, FieldError, register_error_codes

# Spec codes added by 2.1 (module file §3, SD §10.3).
register_error_codes(
    {
        "EMAIL_TAKEN": 409,
        "ACCOUNT_LOCKED": 423,
        "INVALID_OR_EXPIRED_TOKEN": 400,
        "FIELD_NOT_EDITABLE": 400,
        "USE_CHANGE_REQUEST": 400,
        "NOT_EDITABLE_IN_STATUS": 403,
        "CHANGE_REQUEST_PENDING": 409,
        "RATE_LIMITED": 429,
    },
    {
        "EMAIL_TAKEN": "This email is already registered.",
        "ACCOUNT_LOCKED": "Too many failed attempts.",
        "INVALID_OR_EXPIRED_TOKEN": "This link is invalid or has expired.",
        "FIELD_NOT_EDITABLE": "This field cannot be changed.",
        "USE_CHANGE_REQUEST": "To change this, submit a change request.",
        "NOT_EDITABLE_IN_STATUS": "The account cannot be edited in its current status.",
        "CHANGE_REQUEST_PENDING": "A change request is already under review.",
        "RATE_LIMITED": "Too many requests. Try again in a minute.",
    },
)

FIELD_REQUIRED = "FIELD_REQUIRED"
LENGTH_INVALID = "LENGTH_INVALID"
EMAIL_INVALID = "EMAIL_INVALID"
PHONE_INVALID = "PHONE_INVALID"
PASSWORD_WEAK = "PASSWORD_WEAK"
LOCATION_REQUIRED = "LOCATION_REQUIRED"
LOCATION_INVALID = "LOCATION_INVALID"
PARTICIPANTS_INVALID = "PARTICIPANTS_INVALID"
DOCUMENT_REQUIRED = "DOCUMENT_REQUIRED"
CATEGORY_INVALID = "CATEGORY_INVALID"
REASON_REQUIRED = "REASON_REQUIRED"
CHANGE_NOTHING_CHANGED = "CHANGE_NOTHING_CHANGED"
INVALID_FORMAT = "INVALID_FORMAT"

_EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
_PHONE = re.compile(r"^\+?[0-9]{8,15}$")
_LETTER = re.compile(r"[^\W\d_]")
_DIGIT = re.compile(r"\d")
_EASTERN = {ord(c): str(i) for i, c in enumerate("٠١٢٣٤٥٦٧٨٩")} | {ord(c): str(i) for i, c in enumerate("۰۱۲۳۴۵۶۷۸۹")}


def normalize_digits(value: str) -> str:
    """BR-BIA-01: Eastern Arabic digits are accepted and stored as 0–9."""
    return value.translate(_EASTERN)


def clean(value: Any) -> str | None:
    """GR-14: user text is trimmed; empty means absent."""
    if value is None:
        return None
    text = str(value).strip()
    return text or None


class Errors:
    """Collects field errors; raise_if_any() → 400 VALIDATION_ERROR with `fields`."""

    def __init__(self) -> None:
        self.items: list[FieldError] = []

    def add(self, field: str, code: str | None) -> None:
        if code is not None and all(f.field != field for f in self.items):
            self.items.append(FieldError(field, code))

    def raise_if_any(self) -> None:
        if self.items:
            raise AppError(ErrorCode.VALIDATION_ERROR, fields=self.items)


def length(value: str | None, lo: int, hi: int, *, required: bool = True) -> str | None:
    if value is None:
        return FIELD_REQUIRED if required else None
    return LENGTH_INVALID if not (lo <= len(value) <= hi) else None


def email_code(value: str | None) -> str | None:
    if value is None:
        return FIELD_REQUIRED
    return None if _EMAIL.match(value) and len(value) <= 254 else EMAIL_INVALID


def phone_value(value: str | None) -> tuple[str | None, str | None]:
    """(normalized phone, code)."""
    if value is None:
        return None, FIELD_REQUIRED
    p = normalize_digits(value).replace(" ", "")
    return (p, None) if _PHONE.match(p) else (None, PHONE_INVALID)


def password_code(value: str | None) -> str | None:
    if not value:
        return FIELD_REQUIRED
    return None if len(value) >= 8 and _LETTER.search(value) and _DIGIT.search(value) else PASSWORD_WEAK


def participants_value(value: Any) -> tuple[int | None, str | None]:
    if value is None or (isinstance(value, str) and not value.strip()):
        return None, FIELD_REQUIRED
    if isinstance(value, bool):
        return None, PARTICIPANTS_INVALID
    try:
        n = int(normalize_digits(str(value)).strip()) if not isinstance(value, int) else value
    except ValueError:
        return None, PARTICIPANTS_INVALID
    return (n, None) if n >= 1 else (None, PARTICIPANTS_INVALID)


def location_value(lat: Any, lng: Any, *, required: bool) -> tuple[tuple[float, float] | None, str | None]:
    """((lat, lng) or None, code). Both or neither; −90..90 / −180..180."""
    if lat in (None, "") and lng in (None, ""):
        return None, (LOCATION_REQUIRED if required else None)
    try:
        la, lo = float(normalize_digits(str(lat))), float(normalize_digits(str(lng)))
    except (TypeError, ValueError):
        return None, LOCATION_INVALID
    if not (-90 <= la <= 90 and -180 <= lo <= 180):
        return None, LOCATION_INVALID
    return (la, lo), None


def reason_value(value: Any, *, required: bool) -> str | None:
    """GR-14 / BR-OVAM-02: not blank after trim where required; ≤ 500."""
    text = clean(value)
    errors = Errors()
    if text is None:
        errors.add("reason", REASON_REQUIRED if required else None)
    elif len(text) > 500:
        errors.add("reason", LENGTH_INVALID)
    errors.raise_if_any()
    return text
