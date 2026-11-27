"""Session plumbing shared by every module: create a session, log out, save the language.
Login itself (with the lockout of FR-OVAM-04.2) is module 2.1 (app.modules.ovam.service)."""

from __future__ import annotations

import uuid
from collections.abc import Callable

from sqlalchemy.orm import Session

from app.core.auth.models import Account, AuthSession, Language, SessionEndReason
from app.core.auth.passwords import new_session_token
from app.core.clock import utcnow
from app.core.db import unit_of_work
from app.core.permissions import Principal, end_session


def open_session(session: Session, account: Account) -> str:
    """Create a session for [account] in the caller's transaction; returns the token for the client."""
    token, token_hash = new_session_token()
    session.add(AuthSession(account_id=account.id, token_hash=token_hash, last_seen_at=utcnow()))
    return token


LogoutHook = Callable[[Session, uuid.UUID], None]
_logout_hooks: list[LogoutHook] = []


def register_logout_hook(hook: LogoutHook) -> None:
    """Modules that keep per-session state register cleanup here (2.8: the device token, Q-15).
    Hooks run inside the logout transaction, so core auth never imports a module."""
    if hook not in _logout_hooks:
        _logout_hooks.append(hook)


def logout(session: Session, principal: Principal) -> None:
    """FR-OVAM-04.5: ends this session only."""
    with unit_of_work(session) as uow:
        auth_session = uow.session.get(AuthSession, principal.session_id, with_for_update=True)
        if auth_session is not None and auth_session.ended_at is None:
            end_session(uow.session, auth_session, SessionEndReason.LOGOUT)
            for hook in _logout_hooks:
                hook(uow.session, auth_session.id)


def set_language(session: Session, principal: Principal, language: Language) -> Account:
    """FR-BIA-03: the language is saved to the account and applied at the next login.
    A preference: no expected_version; a no-op changes nothing (GR-08)."""
    with unit_of_work(session) as uow:
        account = uow.session.get(Account, principal.id, with_for_update=True, populate_existing=True)
        assert account is not None
        if account.preferred_language != language.value:
            account.preferred_language = language.value
    return account
