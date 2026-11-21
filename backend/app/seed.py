"""Development seed: `python -m app.seed`. Idempotent; refused when ENV=prod.

Creates one administrator, one Approved organization per category (Part I §2) and one Pending
organization. All seeded accounts share the development password in SEED_PASSWORD below; it is a
test value for local machines only.
"""

from __future__ import annotations

import logging
from dataclasses import dataclass

from sqlalchemy import select

from app.core.audit import ActorType, write_status_log
from app.core.auth.models import (
    CATEGORY_TYPE,
    Account,
    AccountStatus,
    AccountStatusLog,
    Category,
    Language,
    Role,
)
from app.core.auth.passwords import hash_password
from app.core.config import get_config
from app.core.db import unit_of_work
from app.core.logging import configure_logging
from app.models import load_all_models

log = logging.getLogger("ne3meh.seed")

SEED_PASSWORD = "Ne3meh-dev-2026"  # development/test only — never used in production


@dataclass(frozen=True)
class SeedAccount:
    email: str
    name: str
    role: Role
    status: AccountStatus
    category: Category | None
    language: Language


SEED_ACCOUNTS: tuple[SeedAccount, ...] = (
    SeedAccount("admin@ne3meh.test", "Ne3meh Admin", Role.ADMIN, AccountStatus.APPROVED, None, Language.EN),
    SeedAccount("donator@ne3meh.test", "مطعم الياسمين", Role.ORG, AccountStatus.APPROVED, Category.BUSINESS, Language.AR),
    SeedAccount("receiver@ne3meh.test", "جمعية الخير الخيرية", Role.ORG, AccountStatus.APPROVED, Category.CHARITY, Language.AR),
    SeedAccount("school@ne3meh.test", "Amman Model School", Role.ORG, AccountStatus.APPROVED, Category.SCHOOL_UNIVERSITY, Language.EN),
    SeedAccount("volunteer@ne3meh.test", "Helping Hands Volunteers", Role.ORG, AccountStatus.APPROVED, Category.INDEPENDENT_VOLUNTEER, Language.EN),
    SeedAccount("pending@ne3meh.test", "سوبرماركت النور", Role.ORG, AccountStatus.PENDING_APPROVAL, Category.BUSINESS, Language.AR),
)


def seed() -> list[str]:
    if get_config().env == "prod":
        raise SystemExit("refusing to seed a production database")
    created: list[str] = []
    password_hash = hash_password(SEED_PASSWORD)
    with unit_of_work() as uow:
        s = uow.session
        for spec in SEED_ACCOUNTS:
            if s.execute(select(Account.id).where(Account.email == spec.email)).first():
                continue
            org_type, kind = CATEGORY_TYPE[spec.category] if spec.category else (None, None)
            account = Account(
                email=spec.email,
                password_hash=password_hash,
                role=spec.role.value,
                status=spec.status.value,
                category=spec.category.value if spec.category else None,
                org_type=org_type.value if org_type else None,
                kind=kind.value if kind else None,
                name=spec.name,
                language=spec.language.value,
            )
            s.add(account)
            s.flush()
            if spec.role == Role.ORG:
                # GR-10: the same history registration and approval would leave, written by SYSTEM.
                write_status_log(s, AccountStatusLog, account_id=account.id, from_status=None,
                                 to_status=AccountStatus.PENDING_APPROVAL.value, event="SEED_REGISTERED",
                                 actor_type=ActorType.SYSTEM, actor_id=None)
                if spec.status != AccountStatus.PENDING_APPROVAL:
                    write_status_log(s, AccountStatusLog, account_id=account.id,
                                     from_status=AccountStatus.PENDING_APPROVAL.value, to_status=spec.status.value,
                                     event="SEED_APPROVED", actor_type=ActorType.SYSTEM, actor_id=None)
            created.append(spec.email)
    return created


def main() -> None:
    configure_logging()
    load_all_models()
    created = seed()
    log.info("seed done: %d account(s) created %s", len(created), created)


if __name__ == "__main__":
    main()
