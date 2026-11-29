"""The only door to the AI (CLAUDE.md §7). Three calls: extract (2.3), same_type and explain (2.5).

Inputs carry ONLY what §2.3 / §2.5 allow (GR-16, NFR-PRIV-04). Masking of emails and
phone-like numbers (BR-AIDIE-04) is done by the caller before building these requests.
Every answer is validated by the calling module; the AI never decides (P5).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal
from enum import StrEnum
from typing import Protocol


class AiFailure(StrEnum):
    """Failure codes from FR-AIDIE-06 that come from the provider."""

    AI_UNAVAILABLE = "AI_UNAVAILABLE"
    AI_TIMEOUT = "AI_TIMEOUT"
    AI_RESPONSE_INVALID = "AI_RESPONSE_INVALID"


class AiError(Exception):
    def __init__(self, code: AiFailure, detail: str = "") -> None:
        self.code = code
        super().__init__(f"{code}: {detail}" if detail else code.value)


# ---- extract (FR-AIDIE-01/02) -------------------------------------------------------------


@dataclass(frozen=True)
class ExtractRequest:
    """Exactly what FR-AIDIE-01 allows to leave the backend, and nothing else."""

    masked_text: str  # already masked per BR-AIDIE-04
    category_codes: tuple[str, ...]
    unit_codes: tuple[str, ...]
    instruction: str = ""  # the fixed instruction (2.3 always sets it)


@dataclass(frozen=True)
class ExtractedItem:
    """Raw values as the provider answered; 2.3 validates each one (BR-AIDIE-06)."""

    name: str | None
    quantity: Decimal | None
    unit: str | None
    category: str | None
    expiry_date: str | None  # complete calendar date only, validated by 2.3
    notes: str | None
    ambiguous_fields: tuple[str, ...] = ()


@dataclass(frozen=True)
class ExtractResult:
    items: tuple[ExtractedItem, ...]


# ---- same_type (FR-AIDM-03, suitability) ---------------------------------------------------


class SSource(StrEnum):
    AI = "AI"
    FALLBACK = "FALLBACK"  # AI failed or answered invalidly -> S = 0.5


@dataclass(frozen=True)
class SameTypePair:
    pair_key: str  # opaque; never an id that identifies an organization
    category_code: str
    offer_item_name: str  # masked per BR-AIDIE-04
    request_item_name: str  # masked per BR-AIDIE-04


@dataclass(frozen=True)
class SameTypeAnswer:
    same_type: bool | None  # None when source is FALLBACK
    source: SSource
    reason: str | None = None  # ≤ 200 chars, administrators only


# ---- explain (FR-AIDM-03, display-only explanation) ----------------------------------------


class ExplanationSource(StrEnum):
    AI = "AI"
    TEMPLATE = "TEMPLATE"  # 2.5 renders its own template text


@dataclass(frozen=True)
class ExplainRequest:
    components: dict[str, Decimal]  # S, Q, L, A, U
    weights: dict[str, int]
    flags: tuple[str, ...] = field(default_factory=tuple)


@dataclass(frozen=True)
class Explanation:
    source: ExplanationSource
    text_en: str | None = None  # ≤ 300 chars, validated by 2.5
    text_ar: str | None = None


class AiProvider(Protocol):
    def extract(self, request: ExtractRequest) -> ExtractResult:
        """Raises AiError on failure."""
        ...

    def same_type(self, pairs: list[SameTypePair]) -> dict[str, SameTypeAnswer]:
        """One answer per pair_key. Raises AiError when the whole call fails (the AI is down,
        BR-AIDM-30); a missing or invalid answer for one pair has same_type None (2.5 brief C2)."""
        ...

    def explain(self, request: ExplainRequest) -> Explanation:
        """Never raises: failures become ExplanationSource.TEMPLATE."""
        ...
