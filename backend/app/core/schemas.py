"""Shared API types: GR-13 pages, GR-14 text rules."""

from __future__ import annotations

from typing import Annotated, Generic, TypeVar

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, StringConstraints

from app.core.audit import REASON_MAX

PAGE_SIZE = 20  # GR-13: fixed page size
MAX_PAGE = 1_000_000  # technical bound: a larger number overflows the database row offset (audit BUG-008)


class ApiModel(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=False)


# GR-14: free text is trimmed (never translated); a required reason is not blank; ≤ 500 chars.
TrimmedStr = Annotated[str, StringConstraints(strip_whitespace=True)]


def _not_blank(value: str) -> str:
    if not value:
        raise ValueError("blank")
    return value


Reason = Annotated[
    str,
    StringConstraints(strip_whitespace=True, min_length=1, max_length=REASON_MAX),
    AfterValidator(_not_blank),
]
OptionalReason = Annotated[str, StringConstraints(strip_whitespace=True, max_length=REASON_MAX)] | None


class PageParams(ApiModel):
    page: int = Field(default=1, ge=1)

    @property
    def offset(self) -> int:
        return (self.page - 1) * PAGE_SIZE


T = TypeVar("T")


class Page(BaseModel, Generic[T]):
    """List response: items, page, page_size, total (System Design §10.1). Newest first unless stated."""

    items: list[T]
    page: int
    page_size: int = PAGE_SIZE
    total: int
