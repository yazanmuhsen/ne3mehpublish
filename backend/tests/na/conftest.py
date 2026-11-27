"""Fixtures for module 2.8 tests: recording providers instead of FCM/SMTP."""

from __future__ import annotations

import uuid
from collections.abc import Iterator

import pytest

from app.core.db import unit_of_work
from app.modules.na.models import DeviceToken
from app.modules.na.providers import PushMessage, TokenResult, set_providers
from app.modules.na.service import token_hash
from app.modules.na.templates import EmailText


class FakePush:
    """Records every push; per-token outcomes can be scripted (OK by default)."""

    def __init__(self) -> None:
        self.sent: list[tuple[PushMessage, list[str]]] = []
        self.outcome: dict[str, tuple[TokenResult, str | None]] = {}
        self.crash: Exception | None = None

    def send(self, message: PushMessage, tokens: list[str]) -> dict[str, tuple[TokenResult, str | None]]:
        if self.crash is not None:
            raise self.crash
        self.sent.append((message, list(tokens)))
        return {t: self.outcome.get(t, (TokenResult.OK, None)) for t in tokens}


class FakeEmail:
    def __init__(self) -> None:
        self.sent: list[tuple[str, EmailText]] = []
        self.fail: Exception | None = None

    def send(self, to: str, email: EmailText) -> None:
        if self.fail is not None:
            raise self.fail
        self.sent.append((to, email))


@pytest.fixture
def push() -> Iterator[FakePush]:
    fake = FakePush()
    set_providers(push=fake, email=FakeEmail())
    yield fake
    set_providers()


@pytest.fixture
def email(push: FakePush) -> FakeEmail:  # noqa: ARG001 — `push` installs both fakes
    from app.modules.na import providers

    return providers.get_email_provider()  # type: ignore[return-value]


def add_device(account_id: uuid.UUID, token: str | None = None, platform: str = "ANDROID") -> str:
    token = token or f"device-{uuid.uuid4().hex}"
    with unit_of_work() as uow:
        uow.session.add(DeviceToken(account_id=account_id, token=token, token_hash=token_hash(token), platform=platform))
    return token
