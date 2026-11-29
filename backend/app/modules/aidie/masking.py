"""BR-AIDIE-04 masking, applied to the text sent to the AI (never to the stored description).

Removed: email addresses; runs of 7 or more digits (optional leading +); 9 or more digits in groups
separated by single spaces, hyphens or parentheses; Western and Eastern Arabic digits alike.
Kept: dates (YYYY-MM-DD) and quantities ("100000 kg"), which have fewer digits (AC-AIDIE-05).
"""

from __future__ import annotations

import re

EMAIL_MASK = "[email]"
PHONE_MASK = "[phone]"

_D = "[0-9٠-٩۰-۹]"  # Western, Arabic-Indic and Extended Arabic-Indic digits
_EMAIL = re.compile(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+", re.UNICODE)
_DATE = re.compile(rf"(?<!{_D}){_D}{{4}}-{_D}{{2}}-{_D}{{2}}(?!{_D})")
_RUN = re.compile(rf"\+?{_D}{{7,}}")
# A digit group (optionally in parentheses), then more groups each after ONE space, hyphen or parenthesis.
_GROUPED = re.compile(rf"\+?\(?{_D}+\)?(?:[ \-()]\(?{_D}+\)?)+")
_DIGIT = re.compile(_D)


def mask(text: str) -> str:
    """The masked copy of [text]."""
    dates: list[str] = []

    def keep_date(m: re.Match[str]) -> str:
        dates.append(m.group(0))
        return f"\x00{len(dates) - 1}\x00"

    out = _EMAIL.sub(EMAIL_MASK, text)
    out = _DATE.sub(keep_date, out)  # dates are kept, even next to other numbers
    out = _GROUPED.sub(lambda m: PHONE_MASK if len(_DIGIT.findall(m.group(0))) >= 9 else m.group(0), out)
    out = _RUN.sub(PHONE_MASK, out)
    return re.sub(r"\x00(\d+)\x00", lambda m: dates[int(m.group(1))], out)
