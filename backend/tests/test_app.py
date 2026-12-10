"""Health endpoint and the development seed."""

from __future__ import annotations

from sqlalchemy import select

from app.core.auth.models import Account, AccountStatusLog
from app.core.db import new_session
from app.seed import SEED_ACCOUNTS, SEED_PASSWORD, seed


def test_health_ok(client):
    r = client.get("/api/v1/health")
    assert r.status_code == 200 and r.json() == {"status": "ok", "database": "ok"}


def test_seed_creates_admin_one_approved_org_per_category_pending_and_rejected():
    assert len(seed()) == len(SEED_ACCOUNTS)
    with new_session() as s:
        accounts = list(s.execute(select(Account)).scalars())
        logs = list(s.execute(select(AccountStatusLog)).scalars())
    assert [a.role for a in accounts].count("ADMIN") == 1
    approved_orgs = {a.category for a in accounts if a.role == "ORG" and a.status == "APPROVED"}
    assert approved_orgs == {"BUSINESS", "CHARITY", "SCHOOL", "UNIVERSITY", "INDEPENDENT_VOLUNTEER"}
    assert [a.status for a in accounts].count("PENDING") == 1
    assert [a.status for a in accounts].count("REJECTED") == 1
    # GR-10: registration by the organization, then the administrator's decision (5 approved + 1 rejected).
    assert sorted({log.actor_type for log in logs}) == ["ADMIN", "ORGANIZATION"] and len(logs) == 7 + 6


def test_seed_is_idempotent():
    seed()
    assert seed() == []


def test_seeded_accounts_can_log_in(client):
    seed()
    for spec in SEED_ACCOUNTS:
        r = client.post("/api/v1/auth/login", json={"email": spec.email, "password": SEED_PASSWORD})
        assert r.status_code == 200, spec.email
        assert r.json()["account"]["status"] == spec.status.value


def test_cors_is_off_by_default_and_allows_only_configured_origins(monkeypatch):
    """Browser clients (the web build) need CORS; it is configuration, off unless CORS_ORIGINS is set."""
    from fastapi.testclient import TestClient

    from app.core.config import get_config
    from app.main import create_app

    plain = TestClient(create_app()).get("/api/v1/health", headers={"Origin": "http://localhost:8080"})
    assert "access-control-allow-origin" not in plain.headers
    monkeypatch.setenv("CORS_ORIGINS", "http://localhost:8080")
    get_config.cache_clear()
    try:
        web = TestClient(create_app())
        ok = web.get("/api/v1/health", headers={"Origin": "http://localhost:8080"})
        assert ok.headers["access-control-allow-origin"] == "http://localhost:8080"
        other = web.get("/api/v1/health", headers={"Origin": "http://evil.example"})
        assert "access-control-allow-origin" not in other.headers
    finally:
        monkeypatch.delenv("CORS_ORIGINS")
        get_config.cache_clear()
