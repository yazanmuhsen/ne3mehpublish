"""StubAi: the app works without the AI (NFR-REL-05).

- extract   -> AI_UNAVAILABLE (the donor uses Try again or the manual form, FR-AIDIE-06)
- same_type -> AI_UNAVAILABLE: matching proposes every pair reaching the minimum at S = 0.5 as
  FALLBACK and defers the rest (FR-AIDM-03, BR-AIDM-30)
- explain   -> TEMPLATE (2.5 shows its template explanation)
"""

from __future__ import annotations

from app.core.ai.interface import (
    AiError,
    AiFailure,
    ExplainRequest,
    Explanation,
    ExplanationSource,
    ExtractRequest,
    ExtractResult,
    SameTypeAnswer,
    SameTypePair,
    SSource,
)


class StubAi:
    def extract(self, request: ExtractRequest) -> ExtractResult:
        raise AiError(AiFailure.AI_UNAVAILABLE, "stub provider")

    def same_type(self, pairs: list[SameTypePair]) -> dict[str, SameTypeAnswer]:
        raise AiError(AiFailure.AI_UNAVAILABLE, "stub provider")

    def explain(self, request: ExplainRequest) -> Explanation:
        return Explanation(source=ExplanationSource.TEMPLATE)
