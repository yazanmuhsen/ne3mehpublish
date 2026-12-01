"""Test setup: a real PostgreSQL test database (TEST_DATABASE_URL), migrated from empty once per run.

Every test starts from clean tables (settings rows kept). Log tables are append-only even for the
application, so cleanup runs with session_replication_role = replica, which needs a superuser —
true for the compose/CI database user.
"""

from __future__ import annotations

import os

os.environ["ENV"] = "test"  # before any app import: enables the test clock and the test database
os.environ.setdefault("RATE_LIMIT_PER_MINUTE", "100000")  # SD ED-13 limit tested on its own (it overrides config)

import uuid
from collections.abc import Iterator
from dataclasses import dataclass
from datetime import UTC, datetime

import pytest
from alembic import command
from alembic.config import Config as AlembicConfig
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from app.core import clock
from app.core.auth.models import CATEGORY_TYPE, Account, AccountStatus, Category, Role
from app.core.auth.passwords import hash_password
from app.core.config import get_config
from app.core.db import get_engine, unit_of_work
from app.models import load_all_jobs, load_all_models

load_all_models()
load_all_jobs()

BACKEND_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEEP_TABLES = {"alembic_version", "platform_settings", "matching_settings", "matching_retry_state", "tag"}  # tag: 2.15 seeded definitions
TEST_PASSWORD = "Test-pass-123"
_PASSWORD_HASH = hash_password(TEST_PASSWORD)


@pytest.fixture(scope="session", autouse=True)
def migrated_database() -> Iterator[None]:
    url = get_config().effective_database_url
    engine = create_engine(url)
    with engine.begin() as conn:
        conn.execute(text("DROP SCHEMA public CASCADE"))
        conn.execute(text("CREATE SCHEMA public"))
    engine.dispose()
    cfg = AlembicConfig(os.path.join(BACKEND_DIR, "alembic.ini"))
    cfg.set_main_option("script_location", os.path.join(BACKEND_DIR, "alembic"))
    cfg.cmd_opts = type("Opts", (), {"x": [f"url={url}"]})()
    command.upgrade(cfg, "head")
    yield
    get_engine().dispose()


@pytest.fixture(autouse=True)
def clean_tables(migrated_database: None) -> Iterator[None]:
    yield
    with get_engine().begin() as conn:
        tables = [
            r[0]
            for r in conn.execute(text("SELECT tablename FROM pg_tables WHERE schemaname = 'public'"))
            if r[0] not in KEEP_TABLES
        ]
        conn.execute(text("SET LOCAL session_replication_role = replica"))
        for table in tables:
            conn.execute(text(f'DELETE FROM "{table}"'))


@pytest.fixture
def fixed_clock() -> Iterator[clock.FixedClock]:
    fc = clock.FixedClock(datetime(2026, 11, 21, 9, 0, tzinfo=UTC))
    clock.use_clock(fc)
    yield fc
    clock.reset_clock()


@pytest.fixture(scope="session")
def app():  # noqa: ANN201
    from app.main import app as fastapi_app

    from tests.gr02_routes import router as gr02_router

    fastapi_app.include_router(gr02_router, prefix="/api/v1")
    return fastapi_app


@pytest.fixture
def client(app) -> TestClient:  # noqa: ANN001
    return TestClient(app, raise_server_exceptions=False)


@dataclass
class TestAccount:
    id: uuid.UUID
    email: str
    password: str = TEST_PASSWORD


def make_account(
    *,
    role: Role = Role.ORG,
    status: AccountStatus = AccountStatus.APPROVED,
    category: Category | None = Category.BUSINESS,
    language: str = "AR",
    email: str | None = None,
    name: str = "Test Org",
) -> TestAccount:
    """A complete account of the given category (BR-OVAM-01 fields filled, sample document stored)."""
    from app.seed import _sample_document

    if role == Role.ADMIN:
        category, status = None, AccountStatus.APPROVED
    org_type, kind = CATEGORY_TYPE[category] if category else (None, None)
    email = email or f"user-{uuid.uuid4().hex[:10]}@test.example"
    org: dict = {}
    if category is not None:
        org = {"address_text": "Amman", "contact_person_name": "Test Contact", "phone": "+962791234567"}
        if category == Category.INDEPENDENT_VOLUNTEER:
            org["participant_count"] = 5
        else:
            org["registration_number"] = "REG-1"
        if category in (Category.BUSINESS, Category.CHARITY):
            org.update(latitude=31.95, longitude=35.91)
    with unit_of_work() as uow:
        doc = _sample_document(uow, None) if category and category != Category.INDEPENDENT_VOLUNTEER else None
        acc = Account(
            email=email,
            password_hash=_PASSWORD_HASH,
            role=role.value,
            status=status.value,
            category=category.value if category else None,
            org_type=org_type.value if org_type else None,
            kind=kind.value if kind else None,
            name=name,
            preferred_language=language.upper(),
            document_file_id=doc.id if doc else None,
            **org,
        )
        uow.session.add(acc)
        uow.session.flush()
        if doc is not None:
            doc.owner_account_id = acc.id
        account_id = acc.id
    return TestAccount(account_id, email)


def set_status(account_id: uuid.UUID, status: AccountStatus) -> None:
    with unit_of_work() as uow:
        uow.session.get(Account, account_id).status = status.value


def login(client: TestClient, account: TestAccount) -> dict[str, str]:
    r = client.post("/api/v1/auth/login", json={"email": account.email, "password": account.password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['session']['token']}"}
