"""Shared fixtures for the module 2.1 tests."""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field
from typing import Any

import pytest
from sqlalchemy import event as sa_event
from fastapi.testclient import TestClient

from app.core.auth.models import Role
from app.modules import na
from app.modules.ovam import stubs
from app.seed import SAMPLE_PDF
from tests.conftest import TestAccount, login, make_account

PDF = SAMPLE_PDF
PNG = bytes.fromhex("89504e470d0a1a0a") + b"\0" * 64
JPG = b"\xff\xd8\xff\xe0" + b"\0" * 64
GIF = b"GIF89a" + b"\0" * 64
PASSWORD = "Secret123"


@dataclass
class Sent:
    """What the 2.8 stubs were asked to deliver, recorded only once the transaction committed (GR-07)."""

    emails: list[tuple[uuid.UUID, str, dict[str, Any]]] = field(default_factory=list)
    notices: list[tuple[uuid.UUID, str, dict[str, Any]]] = field(default_factory=list)
    p1_calls: list[uuid.UUID] = field(default_factory=list)
    tr8_calls: list[uuid.UUID] = field(default_factory=list)

    def events(self, account_id: uuid.UUID) -> tuple[list[str], list[str]]:
        return ([e for a, e, _ in self.emails if a == account_id], [e for a, e, _ in self.notices if a == account_id])

    def reset_link_token(self) -> str:
        [link] = [p["link"] for _, e, p in self.emails if e == "PASSWORD_RESET"][-1:]
        return link.split("token=")[1]


@pytest.fixture
def sent(monkeypatch) -> Sent:  # noqa: ANN001
    s = Sent()

    # Module 2.8 is real: its outbox rows are written. The wrappers also record each call, but only
    # once the transaction commits (GR-07), so a rolled-back change records nothing.
    real_email, real_notify = na.send_account_email, na.notify

    def email(session, account_id, code, params=None, dedupe_extra=None):  # noqa: ANN001, ANN202
        written = real_email(session, account_id, code, params, dedupe_extra)
        data = dict(params or {})
        sa_event.listen(session, "after_commit", lambda _s: s.emails.append((account_id, str(code), data)), once=True)
        return written

    def notify(session, recipients, code, params=None, target=None, dedupe_extra=None):  # noqa: ANN001, ANN202
        recipients = list(recipients)
        written = real_notify(session, recipients, code, params, target, dedupe_extra)
        data = dict(params or {})
        for rid in recipients:
            sa_event.listen(session, "after_commit", lambda _s, rid=rid: s.notices.append((rid, str(code), data)), once=True)
        return written

    def p1(session, account_id):  # noqa: ANN001, ANN202
        s.p1_calls.append(account_id)
        return [stubs.Recipient(uuid.UUID(int=7), "COUNTERPARTY_UNAVAILABLE", {"account_id": str(account_id)})]

    def tr8(session, account_id):  # noqa: ANN001, ANN202
        s.tr8_calls.append(account_id)

    monkeypatch.setattr(na, "send_account_email", email)
    monkeypatch.setattr(na, "notify", notify)
    monkeypatch.setattr(stubs, "cancel_pending_proposals", p1)
    monkeypatch.setattr(stubs, "request_matching_for_account", tr8)
    return s


@pytest.fixture
def admin(client: TestClient) -> dict[str, str]:
    return login(client, make_account(role=Role.ADMIN))


def business_form(**over: str) -> dict[str, str]:
    form = {
        "category": "BUSINESS", "name": "Al-Amal Restaurant", "registration_number": "123456",
        "address_text": "12 Rainbow St, Amman", "latitude": "31.95", "longitude": "35.91",
        "contact_person_name": "Sara Khaled", "email": f"sara-{uuid.uuid4().hex[:8]}@alamal.example",
        "phone": "+962791234567", "password": PASSWORD, "preferred_language": "EN",
    }
    form.update(over)
    return {k: v for k, v in form.items() if v is not None}


def register(client: TestClient, form: dict[str, str], document: bytes | None = PDF, filename: str = "licence.pdf"):  # noqa: ANN201
    files = {"document": (filename, document, "application/pdf")} if document is not None else None
    if files is None:
        return client.post("/api/v1/auth/register", data=form, files={"unused": ("", b"", "text/plain")})
    return client.post("/api/v1/auth/register", data=form, files=files)


def bearer(response) -> dict[str, str]:  # noqa: ANN001
    return {"Authorization": f"Bearer {response.json()['session']['token']}"}


def code(response) -> str:  # noqa: ANN001
    return response.json()["error"]["code"]


def fields(response) -> set[tuple[str, str]]:  # noqa: ANN001
    return {(f["field"], f["code"]) for f in response.json()["error"].get("fields") or []}


def act(client: TestClient, admin: dict[str, str], account: TestAccount | uuid.UUID | str, action: str, reason: str | None = None):  # noqa: ANN201
    account_id = account.id if isinstance(account, TestAccount) else account
    body = {"reason": reason} if reason is not None else {}
    return client.post(f"/api/v1/admin/accounts/{account_id}/{action}", headers=admin, json=body)
