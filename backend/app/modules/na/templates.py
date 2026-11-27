"""Localized push and email text (FR-BIA-04), rendered at send time in the recipient's
`preferred_language`. User text in params (reasons, names) is inserted as entered (GR-14)."""

from __future__ import annotations

import html
from dataclasses import dataclass
from datetime import datetime
from typing import Any

from app.core.clock import AMMAN
from app.modules.na.catalogue_text import CANCEL_REASONS, LINES, TITLES


def _lang(language: str | None) -> str:
    return "AR" if (language or "").upper() == "AR" else "EN"


def _line(key: str, lang: str, **values: str) -> str:
    text = LINES[key][lang]
    for name, value in values.items():
        text = text.replace("{" + name + "}", value)
    return text


def _s(value: Any) -> str | None:
    return None if value is None or not str(value).strip() else str(value)


def push_text(event: str, params: dict[str, Any], language: str | None) -> tuple[str, str]:
    """(title, body) of a push. Same wording and detail lines as the app's notification center."""
    lang = _lang(language)
    title = TITLES.get(event, {}).get(lang) or LINES["notifGeneric"][lang]
    field = {"name": _line("notifFieldName", lang), "registration_number": _line("notifFieldRegistrationNumber", lang)}
    lines: list[str] = []
    previous, new = params.get("previous"), params.get("new")
    if isinstance(previous, dict) and isinstance(new, dict):
        for key in new:
            lines.append(_line("notifChangeLine", lang, field=field.get(key, key), previous=_s(previous.get(key)) or "—",
                               next=_s(new.get(key)) or "—"))
    requested = params.get("requested")
    if isinstance(requested, dict):
        if _s(requested.get("name")):
            lines.append(_line("notifRequestedName", lang, name=_s(requested["name"])))
        if _s(requested.get("registration_number")):
            lines.append(_line("notifRequestedNumber", lang, number=_s(requested["registration_number"])))
    if _s(params.get("sender_name")):
        lines.append(_line("notifFrom", lang, name=_s(params["sender_name"])))
    if _s(params.get("title")):
        lines.append(_s(params["title"]))
    reason = _s(params.get("reason"))
    if reason:
        lines.append(_line("notifReasonLine", lang, reason=CANCEL_REASONS.get(reason, {}).get(lang) or reason))
    return title, "\n".join(lines)


# ---- email (GR-15: account events and password reset only) ------------------------------------------------

_EMAIL: dict[str, dict[str, tuple[str, list[str]]]] = {
    "ACCOUNT_APPROVED": {
        "EN": ("Your Ne3meh account is approved",
               ["Hello {name},", "Your organization's registration on Ne3meh has been approved. You can now log in and use the app."]),
        "AR": ("تمت الموافقة على حسابكم في نعمة",
               ["مرحباً {name}،", "تمت الموافقة على تسجيل جهتكم في نعمة. يمكنكم الآن تسجيل الدخول واستخدام التطبيق."]),
    },
    "ACCOUNT_REJECTED": {
        "EN": ("Your Ne3meh registration was not approved",
               ["Hello {name},", "Your organization's registration on Ne3meh was not approved.", "Reason: {reason}",
                "You can correct your details in the app and resubmit."]),
        "AR": ("لم تتم الموافقة على تسجيلكم في نعمة",
               ["مرحباً {name}،", "لم تتم الموافقة على تسجيل جهتكم في نعمة.", "السبب: {reason}",
                "يمكنكم تصحيح بياناتكم في التطبيق وإعادة الإرسال."]),
    },
    "ACCOUNT_REACTIVATED": {
        "EN": ("Your Ne3meh account is active again", ["Hello {name},", "Your account has been reactivated. You can log in again."]),
        "AR": ("تمت إعادة تفعيل حسابكم في نعمة", ["مرحباً {name}،", "تمت إعادة تفعيل حسابكم. يمكنكم تسجيل الدخول مجدداً."]),
    },
    "ACCOUNT_SUSPENDED": {
        "EN": ("Your Ne3meh account is suspended",
               ["Hello {name},", "Your account has been suspended.", "Reason: {reason}", "Contact the Ne3meh team if you have questions."]),
        "AR": ("تم إيقاف حسابكم في نعمة",
               ["مرحباً {name}،", "تم إيقاف حسابكم.", "السبب: {reason}", "تواصلوا مع فريق نعمة إن كانت لديكم أسئلة."]),
    },
    "ACCOUNT_DEACTIVATED": {
        "EN": ("Your Ne3meh account is deactivated",
               ["Hello {name},", "Your account has been deactivated.", "Reason: {reason}", "Contact the Ne3meh team if you have questions."]),
        "AR": ("تم إلغاء تفعيل حسابكم في نعمة",
               ["مرحباً {name}،", "تم إلغاء تفعيل حسابكم.", "السبب: {reason}", "تواصلوا مع فريق نعمة إن كانت لديكم أسئلة."]),
    },
    "PASSWORD_RESET": {
        "EN": ("Reset your Ne3meh password",
               ["Hello {name},", "Use this link to set a new password. It works once and expires at {expires} (Amman time).",
                "{link}", "If you didn't ask for this, ignore this email; your password stays the same."]),
        "AR": ("إعادة تعيين كلمة المرور في نعمة",
               ["مرحباً {name}،", "استخدموا هذا الرابط لتعيين كلمة مرور جديدة. يعمل مرة واحدة وتنتهي صلاحيته في {expires} (بتوقيت عمّان).",
                "{link}", "إن لم تطلبوا ذلك، تجاهلوا هذه الرسالة؛ تبقى كلمة المرور كما هي."]),
    },
}
_SIGNATURE = {"EN": "The Ne3meh team", "AR": "فريق نعمة"}


@dataclass(frozen=True)
class EmailText:
    subject: str
    text: str
    html: str


def _expires(value: Any) -> str:
    try:
        moment = datetime.fromisoformat(str(value))
    except ValueError:
        return str(value)
    return moment.astimezone(AMMAN).strftime("%Y-%m-%d %H:%M")  # Western digits in both languages


def email_text(event: str, params: dict[str, Any], language: str | None, name: str) -> EmailText:
    if event not in _EMAIL:
        raise ValueError(f"{event} has no email template (GR-15)")
    lang = _lang(language)
    subject, paragraphs = _EMAIL[event][lang]
    values = {"name": name, "reason": _s(params.get("reason")) or "—", "link": _s(params.get("link")) or "",
              "expires": _expires(params.get("expires_at"))}

    def fill(p: str) -> str:
        for key, value in values.items():
            p = p.replace("{" + key + "}", value)
        return p

    filled = [fill(p) for p in paragraphs] + [_SIGNATURE[lang]]
    text = "\n\n".join(filled)
    direction = "rtl" if lang == "AR" else "ltr"
    body = []
    for raw, done in zip(paragraphs + [""], filled, strict=True):
        if raw == "{link}":
            link = html.escape(values["link"], quote=True)
            body.append(f'<p><a href="{link}">{link}</a></p>')
        else:
            body.append(f"<p>{html.escape(done)}</p>")
    page = (f'<!doctype html><html lang="{lang.lower()}" dir="{direction}"><body style="font-family: sans-serif">'
            + "".join(body) + "</body></html>")
    return EmailText(subject=subject, text=text, html=page)
