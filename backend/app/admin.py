"""System-owner tool for administrator accounts (PFR-OVAM-01.2, BR-OVAM-13): never an API endpoint.

    python -m app.admin create --email lina@ne3meh.org --name "Lina" --language EN

The password is typed at the prompt (not echoed, never on the command line). Administrators are
APPROVED, hold identity fields only, and have equal rights.
"""

from __future__ import annotations

import argparse
import getpass
import sys

from sqlalchemy import select

from app.core.auth.models import Account, AccountStatus, Language, Role
from app.core.auth.passwords import hash_password, password_meets_rules
from app.core.db import unit_of_work
from app.models import load_all_models


def create(email: str, name: str, language: str, password: str) -> None:
    email = email.strip().lower()
    with unit_of_work() as uow:
        if uow.session.execute(select(Account.id).where(Account.email == email)).first():
            raise SystemExit(f"{email} is already registered (emails are reserved forever).")
        uow.session.add(Account(email=email, password_hash=hash_password(password), role=Role.ADMIN.value,
                                status=AccountStatus.APPROVED.value, name=name.strip(), preferred_language=language))


def main(argv: list[str] | None = None) -> None:
    load_all_models()
    parser = argparse.ArgumentParser(prog="python -m app.admin")
    sub = parser.add_subparsers(dest="command", required=True)
    c = sub.add_parser("create", help="create an administrator account")
    c.add_argument("--email", required=True)
    c.add_argument("--name", required=True)
    c.add_argument("--language", choices=[lang.value for lang in Language], default=Language.EN.value)
    args = parser.parse_args(argv)
    password = getpass.getpass("Password (8+ characters, a letter and a digit): ")
    if not password_meets_rules(password) or password != getpass.getpass("Repeat: "):
        sys.exit("Password does not meet the rules or does not match.")
    create(args.email, args.name, args.language, password)
    print(f"Administrator {args.email.strip().lower()} created.")


if __name__ == "__main__":
    main()
