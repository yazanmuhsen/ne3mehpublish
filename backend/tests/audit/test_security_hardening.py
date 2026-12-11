"""Audit 2026-12: security configuration (OWASP A05 "security misconfiguration").

These are engineering safeguards around the API, not business rules: response headers that
tell browsers to be strict, no public API documentation in production, and a refusal to
start in production with development settings.
"""

from __future__ import annotations

import pytest
from fastapi.testclient import TestClient

from app.core.config import Config, production_problems
from app.main import create_app


def test_audit_sec_01_every_answer_carries_the_strict_browser_headers(client: TestClient) -> None:
    for response in (client.get("/api/v1/health"), client.get("/api/v1/offers/mine"), client.get("/api/v1/nope")):
        h = response.headers
        assert h["X-Content-Type-Options"] == "nosniff"  # a stored file is never re-interpreted as a page
        assert h["X-Frame-Options"] == "DENY"
        assert h["Referrer-Policy"] == "no-referrer"
        assert h["Cache-Control"] == "no-store"  # answers hold personal data; proxies must not keep them


def test_audit_sec_01_https_only_header_is_sent_in_production_only(client: TestClient, monkeypatch: pytest.MonkeyPatch) -> None:
    assert "Strict-Transport-Security" not in client.get("/api/v1/health").headers
    prod = _prod_app(monkeypatch)
    assert "max-age=" in TestClient(prod).get("/api/v1/health").headers["Strict-Transport-Security"]


def test_audit_sec_02_api_documentation_is_not_public_in_production(client: TestClient, monkeypatch: pytest.MonkeyPatch) -> None:
    assert client.get("/api/v1/openapi.json").status_code == 200  # development: available
    prod = TestClient(_prod_app(monkeypatch))
    for path in ("/api/v1/docs", "/api/v1/openapi.json", "/docs", "/openapi.json", "/redoc"):
        r = prod.get(path)
        assert r.status_code == 404, path
        assert r.json()["error"]["code"] == "NOT_FOUND"


def _prod_app(monkeypatch: pytest.MonkeyPatch):  # noqa: ANN202
    monkeypatch.setattr("app.main.get_config", lambda: Config(**_GOOD_PROD))
    return create_app()


_GOOD_PROD = dict(
    env="prod",
    database_url="postgresql+psycopg://app:S0me-long-random-secret@db.internal:5432/ne3meh",
    ai_provider="stub",
    email_provider="SMTP",
    smtp_host="smtp.example.org",
    cors_origins="https://app.example.org",
)


def test_audit_sec_03_a_correct_production_configuration_has_no_problems() -> None:
    assert production_problems(Config(**_GOOD_PROD)) == []


@pytest.mark.parametrize(
    ("change", "word"),
    [
        ({"database_url": "postgresql+psycopg://ne3meh:ne3meh@db.internal:5432/ne3meh"}, "DATABASE_URL"),
        ({"ai_provider": "demo"}, "AI_PROVIDER"),
        ({"ai_provider": "anthropic", "anthropic_api_key": None}, "ANTHROPIC_API_KEY"),
        ({"email_provider": "LOG"}, "EMAIL_PROVIDER"),
        ({"cors_origins": "*"}, "CORS_ORIGINS"),
        ({"cors_origins": "http://app.example.org"}, "CORS_ORIGINS"),
        ({"push_provider": "FCM", "fcm_credentials_file": None}, "FCM_CREDENTIALS_FILE"),
    ],
)
def test_audit_sec_03_production_refuses_development_settings(change: dict, word: str) -> None:
    problems = production_problems(Config(**{**_GOOD_PROD, **change}))
    assert any(word in p for p in problems), problems


def test_audit_sec_03_development_and_test_are_not_checked() -> None:
    assert production_problems(Config(env="dev")) == []
    assert production_problems(Config(env="test")) == []


def test_audit_sec_03_the_api_does_not_start_in_production_with_problems(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.core import config

    bad = config.get_config().model_copy(update={"env": "prod", "ai_provider": "demo"})
    monkeypatch.setattr("app.main.get_config", lambda: bad)
    with pytest.raises(RuntimeError, match="AI_PROVIDER"):
        create_app()
