"""Display-only explanations (FR-AIDM-03, DR §2.5 AI interface, C5).

After a proposal is saved (never delaying it), the AI writes an English and an Arabic text from the
components, weights and flags only. Each text must be ≤ 300 characters in the right script, with no
email, URL or run of 3+ digits; otherwise the proposal keeps the template (the app writes it from
template_params in the viewer's language).
"""

from __future__ import annotations

import logging
import re
import uuid

from sqlalchemy import select, update

from app.core.ai import get_ai
from app.core.ai.interface import ExplainRequest, Explanation
from app.core.clock import utcnow
from app.core.db import new_session, unit_of_work
from app.modules.aidm.models import DonationMatch, ExplanationStatus

log = logging.getLogger("ne3meh.aidm.explain")

MAX_LEN = 300
_ARABIC = re.compile(r"[؀-ۿݐ-ݿࢠ-ࣿ]")
_LATIN = re.compile(r"[A-Za-z]")
_EMAIL = re.compile(r"\S+@\S+|@")
_URL = re.compile(r"https?://|www\.|\b[\w-]+\.(com|net|org|io|jo|info|app|dev|co)\b", re.IGNORECASE)
_DIGIT_RUN = re.compile(r"[0-9٠-٩۰-۹]{3,}")


def valid_text(text: str | None, lang: str) -> bool:
    """C5: length, script and no identifying patterns."""
    if not isinstance(text, str):
        return False
    t = text.strip()
    if not t or len(t) > MAX_LEN or _EMAIL.search(t) or _URL.search(t) or _DIGIT_RUN.search(t):
        return False
    if lang == "en":
        return bool(_LATIN.search(t)) and not _ARABIC.search(t)
    return bool(_ARABIC.search(t)) and not _LATIN.search(t)


def request_for(m: DonationMatch) -> ExplainRequest:
    """Only components, weights and flags leave the backend (GR-16)."""
    return ExplainRequest(
        components={"S": m.comp_s, "Q": m.comp_q, "L": m.comp_l, "A": m.comp_a, "U": m.comp_u},
        weights={"S": m.w_s, "Q": m.w_q, "L": m.w_l, "A": m.w_a, "U": m.w_u},
        flags=(m.quantity_fit, m.suitability_source),
    )


def checked(e: Explanation) -> tuple[str, str | None, str | None]:
    if e.source == "AI" and valid_text(e.text_en, "en") and valid_text(e.text_ar, "ar"):
        return "AI", e.text_en.strip(), e.text_ar.strip()  # type: ignore[union-attr]
    return "TEMPLATE", None, None


def explain_one(match_id: uuid.UUID) -> str:
    with new_session() as s:
        m = s.get(DonationMatch, match_id)
        if m is None or m.explanation_status != ExplanationStatus.PENDING:
            return "skip"
        req = request_for(m)
    try:
        source, en, ar = checked(get_ai().explain(req))
    except Exception:  # noqa: BLE001 - never undoes anything; the template stays
        log.exception("explain failed for %s", match_id)
        source, en, ar = "TEMPLATE", None, None
    with unit_of_work() as uow:
        uow.session.execute(update(DonationMatch).where(DonationMatch.id == match_id,
                                                        DonationMatch.explanation_status == ExplanationStatus.PENDING.value)
                            .values(explanation_status=ExplanationStatus.DONE.value, explanation_source=source,
                                    explanation_en=en, explanation_ar=ar, updated_at=utcnow()))
    return source


def explain_pending(limit: int = 10) -> int:
    with new_session() as s:
        ids = s.execute(select(DonationMatch.id).where(DonationMatch.explanation_status == ExplanationStatus.PENDING.value)
                        .order_by(DonationMatch.created_at).limit(limit)).scalars().all()
    for i in ids:
        explain_one(i)
    return len(ids)
