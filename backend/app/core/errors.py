"""GR-04 error model: one exception type -> {"error": {"code", "message", "fields"?, ...}}.

Codes come only from the specs: DR v2.0, plus System Design v1.2 §10.3 where DR is silent
(CLAUDE.md §2). Modules register their own codes with `register_error_codes`.
"""

from __future__ import annotations

import logging
from dataclasses import dataclass
from enum import StrEnum
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

log = logging.getLogger("ne3meh.errors")


class ErrorCode(StrEnum):
    VALIDATION_ERROR = "VALIDATION_ERROR"
    UNAUTHENTICATED = "UNAUTHENTICATED"
    SESSION_EXPIRED = "SESSION_EXPIRED"
    INVALID_CREDENTIALS = "INVALID_CREDENTIALS"
    FORBIDDEN = "FORBIDDEN"
    ACCOUNT_NOT_APPROVED = "ACCOUNT_NOT_APPROVED"
    ACCOUNT_SUSPENDED = "ACCOUNT_SUSPENDED"
    ACCOUNT_DEACTIVATED = "ACCOUNT_DEACTIVATED"
    NOT_FOUND = "NOT_FOUND"
    INVALID_STATUS = "INVALID_STATUS"
    FILE_TOO_LARGE = "FILE_TOO_LARGE"
    FILE_TYPE_NOT_ALLOWED = "FILE_TYPE_NOT_ALLOWED"
    SERVER_ERROR = "SERVER_ERROR"
    SERVICE_UNAVAILABLE = "SERVICE_UNAVAILABLE"


class FieldCode(StrEnum):
    """Values of `fields[].code`.

    PROVISIONAL — Q-04 is open: the real list is in System Design `openapi.yaml`, which was not
    supplied. Replace these when it arrives; the app maps unknown field codes to a generic message.
    """

    REQUIRED = "REQUIRED"
    TOO_SHORT = "TOO_SHORT"
    TOO_LONG = "TOO_LONG"
    OUT_OF_RANGE = "OUT_OF_RANGE"
    INVALID_FORMAT = "INVALID_FORMAT"


# HTTP status per code (System Design §10.3). Modules add theirs via register_error_codes().
_HTTP_STATUS: dict[str, int] = {
    ErrorCode.VALIDATION_ERROR: 400,
    ErrorCode.UNAUTHENTICATED: 401,
    ErrorCode.SESSION_EXPIRED: 401,
    ErrorCode.INVALID_CREDENTIALS: 401,
    ErrorCode.FORBIDDEN: 403,
    ErrorCode.ACCOUNT_NOT_APPROVED: 403,
    ErrorCode.ACCOUNT_SUSPENDED: 403,
    ErrorCode.ACCOUNT_DEACTIVATED: 403,
    ErrorCode.NOT_FOUND: 404,
    ErrorCode.INVALID_STATUS: 409,
    ErrorCode.FILE_TOO_LARGE: 413,
    ErrorCode.FILE_TYPE_NOT_ALLOWED: 415,
    ErrorCode.SERVER_ERROR: 500,
    ErrorCode.SERVICE_UNAVAILABLE: 503,
}

# Default English messages for developers/logs. The app shows its own AR/EN text per code (SR-05).
_MESSAGES: dict[str, str] = {
    ErrorCode.VALIDATION_ERROR: "Some fields are invalid.",
    ErrorCode.UNAUTHENTICATED: "Authentication required.",
    ErrorCode.SESSION_EXPIRED: "Session expired. Please log in again.",
    ErrorCode.INVALID_CREDENTIALS: "Email or password is incorrect.",
    ErrorCode.FORBIDDEN: "Not allowed for this account.",
    ErrorCode.ACCOUNT_NOT_APPROVED: "Account is not approved.",
    ErrorCode.ACCOUNT_SUSPENDED: "Account is suspended.",
    ErrorCode.ACCOUNT_DEACTIVATED: "Account is deactivated.",
    ErrorCode.NOT_FOUND: "Not found.",
    ErrorCode.INVALID_STATUS: "Not allowed in the current status.",
    ErrorCode.FILE_TOO_LARGE: "File is larger than 5 MB.",
    ErrorCode.FILE_TYPE_NOT_ALLOWED: "File type is not allowed.",
    ErrorCode.SERVER_ERROR: "Unexpected error. Nothing was changed.",
    ErrorCode.SERVICE_UNAVAILABLE: "Service unavailable. Nothing was changed.",
}

# Extra top-level keys allowed in the error body (System Design §10.3).
_EXTRA_KEYS = frozenset({"current_status", "current_version", "locked_until", "cancel_reason"})


def register_error_codes(codes: dict[str, int], messages: dict[str, str] | None = None) -> None:
    """Called by a module at import time for its own spec codes (e.g. OFFER_CHANGED: 409)."""
    for code, status in codes.items():
        existing = _HTTP_STATUS.get(code)
        if existing is not None and existing != status:
            raise ValueError(f"error code {code} already registered with HTTP {existing}")
        _HTTP_STATUS[code] = status
    _MESSAGES.update(messages or {})


def http_status_for(code: str) -> int:
    return _HTTP_STATUS[code]


@dataclass(frozen=True)
class FieldError:
    field: str
    code: str

    def as_dict(self) -> dict[str, str]:
        return {"field": self.field, "code": self.code}


class AppError(Exception):
    """The one error type handlers raise. Rendered as GR-04 JSON."""

    def __init__(
        self,
        code: str,
        message: str | None = None,
        *,
        fields: list[FieldError] | None = None,
        **extra: Any,
    ) -> None:
        if code not in _HTTP_STATUS:
            raise ValueError(f"unregistered error code: {code}")
        unknown = set(extra) - _EXTRA_KEYS
        if unknown:
            raise ValueError(f"unknown error keys: {sorted(unknown)}")
        self.code = str(code)
        self.message = message or _MESSAGES.get(code, code)
        self.fields = fields or []
        self.extra = {k: v for k, v in extra.items() if v is not None}
        super().__init__(f"{self.code}: {self.message}")

    @property
    def http_status(self) -> int:
        return _HTTP_STATUS[self.code]

    def body(self) -> dict[str, Any]:
        err: dict[str, Any] = {"code": self.code, "message": self.message}
        if self.fields:
            err["fields"] = [f.as_dict() for f in self.fields]
        for key, value in self.extra.items():
            err[key] = str(value) if not isinstance(value, (int, float, str, bool)) else value
        return {"error": err}


def error_response(error: AppError) -> JSONResponse:
    return JSONResponse(status_code=error.http_status, content=error.body())


# ---- validation -> fields -------------------------------------------------------------

_PYDANTIC_TYPE_TO_FIELD_CODE: dict[str, FieldCode] = {
    "missing": FieldCode.REQUIRED,
    "string_too_short": FieldCode.TOO_SHORT,
    "too_short": FieldCode.TOO_SHORT,
    "string_too_long": FieldCode.TOO_LONG,
    "too_long": FieldCode.TOO_LONG,
    "greater_than": FieldCode.OUT_OF_RANGE,
    "greater_than_equal": FieldCode.OUT_OF_RANGE,
    "less_than": FieldCode.OUT_OF_RANGE,
    "less_than_equal": FieldCode.OUT_OF_RANGE,
}

_LOCATION_PREFIXES = {"body", "query", "path", "header", "cookie"}


def _field_name(loc: tuple[Any, ...]) -> str:
    parts = list(loc)
    if parts and parts[0] in _LOCATION_PREFIXES:
        parts = parts[1:]
    return ".".join(str(p) for p in parts) or "body"


def _field_code(error_type: str) -> str:
    # A validator may raise PydanticCustomError("PARTICIPANTS_BELOW_MINIMUM", ...): an
    # upper-case type is a spec field code and passes through unchanged.
    if error_type.isupper():
        return error_type
    return _PYDANTIC_TYPE_TO_FIELD_CODE.get(error_type, FieldCode.INVALID_FORMAT)


def validation_error_from(exc: RequestValidationError) -> AppError:
    fields: list[FieldError] = []
    seen: set[tuple[str, str]] = set()
    for err in exc.errors():
        fe = FieldError(_field_name(tuple(err.get("loc", ()))), _field_code(err.get("type", "")))
        if (fe.field, fe.code) not in seen:
            seen.add((fe.field, fe.code))
            fields.append(fe)
    return AppError(ErrorCode.VALIDATION_ERROR, fields=fields)


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError) -> JSONResponse:
        return error_response(exc)

    @app.exception_handler(RequestValidationError)
    async def _validation(_: Request, exc: RequestValidationError) -> JSONResponse:
        return error_response(validation_error_from(exc))

    @app.exception_handler(StarletteHTTPException)
    async def _http(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        # Framework-level errors (unknown route, wrong method, bad JSON framing). Unknown
        # routes and methods answer NOT_FOUND so nothing about the API surface is revealed.
        if exc.status_code in (404, 405):
            code = ErrorCode.NOT_FOUND
        elif exc.status_code == 401:
            code = ErrorCode.UNAUTHENTICATED
        elif exc.status_code == 403:
            code = ErrorCode.FORBIDDEN
        elif exc.status_code < 500:
            code = ErrorCode.VALIDATION_ERROR
        else:
            code = ErrorCode.SERVER_ERROR
        return error_response(AppError(code))
