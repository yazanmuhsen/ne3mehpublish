"""DemoAi: a scripted stand-in for demos and live checks (AI_PROVIDER=demo). NOT a real model.

It lets the demo kit show the AI flows without an API key (Q-25): simple pattern rules, no network.
Everything it answers is validated by the calling modules exactly like a real answer (BR-AIDIE-06, P5).

- extract   -> one item per "<number> <unit> <name>" phrase, in English or Arabic (e.g. "20 kg rice and
               3 boxes of milk expiring 2026-12-01", "٢٠ كيلو أرز"). A complete calendar date in the phrase
               becomes the expiry; anything not stated stays empty. A text starting with "FAIL" fails
               (AI_RESPONSE_INVALID) so the failure path can be shown.
- same_type -> two item names are the same type when one contains the other (case-insensitive).
- explain   -> TEMPLATE (2.5 shows its template explanation).
"""

from __future__ import annotations

import re
from decimal import Decimal, InvalidOperation

from app.core.ai.interface import (
    AiError,
    AiFailure,
    ExplainRequest,
    Explanation,
    ExplanationSource,
    ExtractedItem,
    ExtractRequest,
    ExtractResult,
    SameTypeAnswer,
    SameTypePair,
    SSource,
)

_EASTERN = str.maketrans("٠١٢٣٤٥٦٧٨٩٫", "0123456789.")

_UNITS: tuple[tuple[str, str], ...] = (
    ("KG", r"kg|kgs|kilo|kilos|kilogram|kilograms|كيلوغرام|كيلو|كغم|كغ|كجم"),
    ("LITRES", r"l|litre|litres|liter|liters|لتر|لترات|ليتر"),
    ("BOXES", r"box|boxes|carton|cartons|صندوق|صناديق|علبة|علب|كرتونة|كراتين"),
    ("PIECES", r"piece|pieces|pcs|pc|قطعة|قطع|حبة|حبات"),
)
_UNIT_ALT = "|".join(alt for _, alt in _UNITS)
_ITEM = re.compile(rf"(?<![\w.])(\d+(?:\.\d+)?)\s*({_UNIT_ALT})(?![A-Za-z؀-ۿ])\s*(?:of\s+|من\s+)?", re.IGNORECASE)
_DATE = re.compile(r"\b(\d{4}-\d{2}-\d{2})\b")
_TAIL = re.compile(r"\b(expiring|expires|expiry|exp|best before|use by)\b.*$|(تنتهي|ينتهي|الصلاحية|صلاحيتها|صلاحيته).*$", re.IGNORECASE)
_JOIN = re.compile(r"\s*(?:,|،|;|\band\b|\bو(?=\s)|\+|\n)\s*$", re.IGNORECASE)

_CATEGORY_WORDS: tuple[tuple[str, str], ...] = (
    ("COOKED_FOOD", r"meal|meals|cooked|mansaf|soup|stew|sandwich|وجبة|وجبات|مطبوخ|منسف|شوربة|ساندويش"),
    ("FRESH_PRODUCE", r"tomato|cucumber|apple|banana|orange|vegetable|fruit|lettuce|potato|onion|بندورة|طماطم|خيار|تفاح|موز|برتقال|خضار|فواكه|بطاطا|بصل"),
    ("PACKAGED_FOOD", r"rice|milk|bread|pasta|flour|sugar|oil|lentil|beans|canned|juice|biscuit|dates|أرز|رز|حليب|خبز|معكرونة|طحين|سكر|زيت|عدس|فول|معلبات|عصير|بسكويت|تمر"),
    ("CLOTHING", r"shirt|jacket|coat|clothes|clothing|blanket|shoes|قميص|جاكيت|معطف|ملابس|بطانية|بطانيات|أحذية"),
    ("CLEANING_SUPPLIES", r"detergent|bleach|cleaner|cleaning|منظف|منظفات|كلور|تنظيف"),
    ("SCHOOL_SUPPLIES", r"notebook|pencil|pen|backpack|stationery|دفتر|دفاتر|قلم|أقلام|حقيبة|حقائب|قرطاسية"),
    ("HYGIENE_PRODUCTS", r"soap|shampoo|toothpaste|diaper|sanitizer|صابون|شامبو|معجون|حفاضات|معقم"),
    ("FURNITURE", r"chair|table|desk|bed|sofa|cupboard|كرسي|كراسي|طاولة|طاولات|سرير|أسرّة|كنبة|خزانة"),
)


def _unit_code(word: str) -> str | None:
    for code, alt in _UNITS:
        if re.fullmatch(alt, word, re.IGNORECASE):
            return code
    return None


def _category(name: str) -> str | None:
    for code, alt in _CATEGORY_WORDS:
        if re.search(rf"(?<![A-Za-z])(?:{alt})", name, re.IGNORECASE):
            return code
    return None


def _normalize(name: str) -> str:
    return re.sub(r"\s+", " ", name.translate(_EASTERN)).strip().casefold()


class DemoAi:
    def extract(self, request: ExtractRequest) -> ExtractResult:
        text = request.masked_text.translate(_EASTERN).strip()
        if text.upper().startswith("FAIL"):
            raise AiError(AiFailure.AI_RESPONSE_INVALID, "demo provider: scripted failure")
        starts = list(_ITEM.finditer(text))
        items: list[ExtractedItem] = []
        for i, m in enumerate(starts):
            end = starts[i + 1].start() if i + 1 < len(starts) else len(text)
            phrase = text[m.end():end]
            date = _DATE.search(phrase)
            name = _JOIN.sub("", _TAIL.sub("", phrase)).strip(" .،,;:-")
            try:
                quantity = Decimal(m.group(1))
            except InvalidOperation:  # pragma: no cover — the pattern only matches numbers
                quantity = None
            unit = _unit_code(m.group(2))
            category = _category(name) if name else None
            items.append(ExtractedItem(
                name=name or None,
                quantity=quantity,
                unit=unit if unit in request.unit_codes else None,
                category=category if category in request.category_codes else None,
                expiry_date=date.group(1) if date else None,
                notes=None,
            ))
        return ExtractResult(items=tuple(items))

    def same_type(self, pairs: list[SameTypePair]) -> dict[str, SameTypeAnswer]:
        out: dict[str, SameTypeAnswer] = {}
        for p in pairs:
            a, b = _normalize(p.offer_item_name), _normalize(p.request_item_name)
            same = bool(a) and bool(b) and (a in b or b in a)
            out[p.pair_key] = SameTypeAnswer(same_type=same, source=SSource.AI, reason="demo provider: name comparison")
        return out

    def explain(self, request: ExplainRequest) -> Explanation:
        return Explanation(source=ExplanationSource.TEMPLATE)
