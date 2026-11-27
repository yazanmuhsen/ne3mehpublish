"""Push and email providers, chosen by configuration (contract "Configuration", NFR-REL-05).

- Push: LOG (development, tests) or FCM HTTP v1 with a service-account key (Q-17).
- Email: LOG or SMTP (Mailpit locally).
Providers only send; the senders decide retries, token clean-up and statuses.
"""

from __future__ import annotations

import json
import logging
import smtplib
from dataclasses import dataclass, field
from email.message import EmailMessage
from enum import StrEnum
from pathlib import Path
from typing import Protocol

import httpx

from app.core.config import get_config
from app.modules.na.templates import EmailText

log = logging.getLogger("ne3meh.na.providers")


# ---- push ---------------------------------------------------------------------------------------------


class TokenResult(StrEnum):
    OK = "OK"
    INVALID = "INVALID"  # unregistered / malformed: delete the token
    RETRY = "RETRY"  # temporary: try again later


@dataclass(frozen=True)
class PushMessage:
    title: str
    body: str
    data: dict[str, str] = field(default_factory=dict)


class PushProvider(Protocol):
    def send(self, message: PushMessage, tokens: list[str]) -> dict[str, tuple[TokenResult, str | None]]: ...


class LogPushProvider:
    def send(self, message: PushMessage, tokens: list[str]) -> dict[str, tuple[TokenResult, str | None]]:
        for token in tokens:
            log.info("push (LOG) to …%s: %s | %s | %s", token[-6:], message.title, message.body.replace("\n", " / "), message.data)
        return {t: (TokenResult.OK, None) for t in tokens}


class _HttpxRequest:
    """google-auth's transport interface on top of httpx (avoids adding `requests`)."""

    def __init__(self, client: httpx.Client) -> None:
        self._client = client

    def __call__(self, url, method="GET", body=None, headers=None, timeout=None, **kwargs):  # noqa: ANN001, ANN204
        response = self._client.request(method, url, content=body, headers=headers, timeout=timeout or 30)

        class _Response:
            status = response.status_code
            headers = dict(response.headers)
            data = response.content

        return _Response()


class FcmPushProvider:
    """Firebase Cloud Messaging HTTP v1 (APNs through FCM). Android: high priority on channel
    `ne3meh_default`, so delivery works while the app is closed (PFR-NA-01)."""

    SCOPE = "https://www.googleapis.com/auth/firebase.messaging"

    def __init__(self, credentials_file: Path, client: httpx.Client | None = None) -> None:
        from google.oauth2 import service_account

        info = json.loads(Path(credentials_file).read_text(encoding="utf-8"))
        self._project = info["project_id"]
        self._credentials = service_account.Credentials.from_service_account_info(info, scopes=[self.SCOPE])
        self._client = client or httpx.Client(timeout=30)

    def _access_token(self) -> str:
        if not self._credentials.valid:
            self._credentials.refresh(_HttpxRequest(self._client))
        return self._credentials.token

    def send(self, message: PushMessage, tokens: list[str]) -> dict[str, tuple[TokenResult, str | None]]:
        url = f"https://fcm.googleapis.com/v1/projects/{self._project}/messages:send"
        results: dict[str, tuple[TokenResult, str | None]] = {}
        try:
            bearer = self._access_token()
        except Exception as exc:  # noqa: BLE001 — auth failure: every token retries later
            return {t: (TokenResult.RETRY, f"auth: {exc}") for t in tokens}
        for token in tokens:
            payload = {
                "message": {
                    "token": token,
                    "notification": {"title": message.title, "body": message.body},
                    "data": message.data,
                    "android": {"priority": "HIGH", "notification": {"channel_id": "ne3meh_default"}},
                    "apns": {"payload": {"aps": {"sound": "default"}}},
                }
            }
            try:
                r = self._client.post(url, json=payload, headers={"Authorization": f"Bearer {bearer}"})
            except httpx.HTTPError as exc:
                results[token] = (TokenResult.RETRY, f"network: {exc}")
                continue
            results[token] = classify_fcm_response(r.status_code, r.text)
        return results


def classify_fcm_response(status: int, body: str) -> tuple[TokenResult, str | None]:
    """FCM v1 errors: UNREGISTERED (404) or an invalid token (400 INVALID_ARGUMENT about the token)
    mean the token is gone; 429/5xx/401/403 are temporary or configuration problems → retry."""
    if 200 <= status < 300:
        return TokenResult.OK, None
    text = body or ""
    if status == 404 or "UNREGISTERED" in text:
        return TokenResult.INVALID, f"{status} UNREGISTERED"
    if status == 400 and "registration token" in text.lower():
        return TokenResult.INVALID, f"{status} invalid token"
    return TokenResult.RETRY, f"{status} {text[:300]}"


# ---- email --------------------------------------------------------------------------------------------


class EmailProvider(Protocol):
    def send(self, to: str, email: EmailText) -> None: ...


class LogEmailProvider:
    def send(self, to: str, email: EmailText) -> None:
        log.info("email (LOG) to %s: %s\n%s", to, email.subject, email.text)


class SmtpEmailProvider:
    def __init__(self, host: str, port: int, sender: str, user: str | None = None, password: str | None = None,
                 starttls: bool = False) -> None:
        self.host, self.port, self.sender, self.user, self.password, self.starttls = host, port, sender, user, password, starttls

    def send(self, to: str, email: EmailText) -> None:
        msg = EmailMessage()
        msg["From"] = self.sender
        msg["To"] = to
        msg["Subject"] = email.subject
        msg.set_content(email.text)
        msg.add_alternative(email.html, subtype="html")
        with smtplib.SMTP(self.host, self.port, timeout=30) as smtp:
            if self.starttls:
                smtp.starttls()
            if self.user:
                smtp.login(self.user, self.password or "")
            smtp.send_message(msg)


# ---- selection (tests replace them with set_providers) -------------------------------------------------

_push: PushProvider | None = None
_email: EmailProvider | None = None


def get_push_provider() -> PushProvider:
    global _push
    if _push is None:
        cfg = get_config()
        if cfg.push_provider == "FCM":
            if cfg.fcm_credentials_file is None:
                raise RuntimeError("PUSH_PROVIDER=FCM needs FCM_CREDENTIALS_FILE (Q-17)")
            _push = FcmPushProvider(cfg.fcm_credentials_file)
        else:
            _push = LogPushProvider()
    return _push


def get_email_provider() -> EmailProvider:
    global _email
    if _email is None:
        cfg = get_config()
        _email = (
            SmtpEmailProvider(cfg.smtp_host, cfg.smtp_port, cfg.smtp_from, cfg.smtp_user, cfg.smtp_password, cfg.smtp_starttls)
            if cfg.email_provider == "SMTP"
            else LogEmailProvider()
        )
    return _email


def set_providers(push: PushProvider | None = None, email: EmailProvider | None = None) -> None:
    """Tests and the worker can swap providers; None resets to the configured one."""
    global _push, _email
    _push, _email = push, email
