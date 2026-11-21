"""Login / logout / language. Lockout, rate limit and password reset come with module 2.1."""

from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AuthSession, Language, SessionEndReason
from app.core.auth.passwords import hash_password, needs_rehash, new_session_token, verify_password
from app.core.clock import utcnow
from app.core.db import unit_of_work
from app.core.errors import AppError, ErrorCode
from app.core.permissions import Principal, end_session, lock_account_for_update

_REFUSED = {
    "SUSPENDED": ErrorCode.ACCOUNT_SUSPENDED,
    "DEACTIVATED": ErrorCode.ACCOUNT_DEACTIVATED,
}


def normalize_email(email: str) -> str:
    return email.strip().lower()


def login(session: Session, email: str, password: str) -> tuple[str, Account]:
    """FR-OVAM-04: unknown email and wrong password answer the same INVALID_CREDENTIALS.

    The password is checked before the status, so a Suspended/Deactivated refusal never reveals
    anything to someone who does not know the password. Pending/Rejected accounts log in and see
    the status screen (FR-OVAM-01, GR-01).
    """
    account = session.execute(select(Account).where(Account.email == normalize_email(email))).scalar_one_or_none()
    if not verify_password(account.password_hash if account else None, password) or account is None:
        session.rollback()
        raise AppError(ErrorCode.INVALID_CREDENTIALS)

    with unit_of_work(session) as uow:
        account = uow.session.get(Account, account.id, with_for_update=True, populate_existing=True)
        assert account is not None
        if account.status in _REFUSED:  # GR-03: read inside the transaction
            raise AppError(_REFUSED[account.status])
        token, token_hash = new_session_token()
        uow.session.add(AuthSession(account_id=account.id, token_hash=token_hash, last_seen_at=utcnow()))
        account.last_login_at = utcnow()
        if needs_rehash(account.password_hash):
            account.password_hash = hash_password(password)
    return token, account


def logout(session: Session, principal: Principal) -> None:
    with unit_of_work(session) as uow:
        auth_session = uow.session.get(AuthSession, principal.session_id, with_for_update=True)
        if auth_session is not None and auth_session.ended_at is None:
            end_session(uow.session, auth_session, SessionEndReason.LOGOUT)


def set_language(session: Session, principal: Principal, language: Language) -> Account:
    """FR-BIA-03: the language is saved to the account and applied at the next login.

    A preference, not a business record: no expected_version; a no-op changes nothing (GR-08).
    Pending/Rejected accounts may change it too (status screen), so no approval re-check here.
    """
    with unit_of_work(session) as uow:
        account = uow.session.get(Account, principal.id, with_for_update=True, populate_existing=True)
        assert account is not None
        if account.language != language.value:
            account.language = language.value
    return account


__all__ = ["login", "logout", "normalize_email", "set_language", "lock_account_for_update"]
