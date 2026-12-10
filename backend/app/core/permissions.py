"""GR-02 check order as reusable FastAPI dependencies.

    authenticate -> role -> status gate (GR-01) -> organization type (FORBIDDEN)
    -> ownership/involvement (NOT_FOUND, never 403) -> target state (INVALID_STATUS + current_status)

Steps 1-4 are declared per endpoint with `access(...)` (SD ED-22); steps 5-6 run in the handler,
inside the transaction for writes, with `load_owned` / `owned_or_404` and `require_state`.

GR-03: the account's status is read from the database on every request and never copied into the
token; `lock_account_for_update` re-reads it inside a state-changing transaction.
"""

from __future__ import annotations

import uuid
from collections.abc import Callable, Iterable
from dataclasses import dataclass
from datetime import timedelta
from typing import Any, TypeVar

from fastapi import Depends, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus, AuthSession, OrgType, Role, SessionEndReason
from app.core.auth.passwords import hash_token
from app.core.clock import utcnow
from app.core.db import Base, get_session, lock_in_order
from app.core.errors import AppError, ErrorCode
from app.core.logging import account_id_var
from app.core.settings import get_platform_settings

_REFUSED_AT_AUTH = {
    AccountStatus.SUSPENDED.value: (ErrorCode.ACCOUNT_SUSPENDED, SessionEndReason.ACCOUNT_SUSPENDED),
    AccountStatus.DEACTIVATED.value: (ErrorCode.ACCOUNT_DEACTIVATED, SessionEndReason.ACCOUNT_DEACTIVATED),
}
_NOT_APPROVED = {AccountStatus.PENDING.value, AccountStatus.REJECTED.value}


@dataclass(frozen=True)
class Principal:
    """The caller of this request, read from the database at query time (GR-03).

    id/role/status/org_type/category are plain copies taken at authentication, so they stay
    readable after the request's session is rolled back or committed (which expires ORM objects).
    State-changing transactions still re-read the status under a lock (lock_account_for_update).
    """

    account: Account
    session_id: uuid.UUID
    id: uuid.UUID
    role: str
    status: str
    org_type: str | None
    category: str | None

    @classmethod
    def of(cls, account: Account, session_id: uuid.UUID) -> Principal:
        return cls(account=account, session_id=session_id, id=account.id, role=account.role, status=account.status,
                   org_type=account.org_type, category=account.category)

    @property
    def is_admin(self) -> bool:
        return self.role == Role.ADMIN.value


def _bearer_token(request: Request) -> str | None:
    header = request.headers.get("authorization", "")
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "bearer" or not token.strip():
        return None
    return token.strip()


def end_session(session: Session, auth_session: AuthSession, reason: SessionEndReason) -> None:
    auth_session.ended_at = utcnow()
    auth_session.end_reason = reason.value


# ---- 1. authenticate ------------------------------------------------------------------------------


def authenticate(request: Request, session: Session = Depends(get_session)) -> Principal:
    """Valid, open, non-idle session of an account that is not Suspended/Deactivated.

    - no/unknown/ended token          -> 401 UNAUTHENTICATED
    - idle > session_idle_minutes     -> session ended (IDLE), 401 SESSION_EXPIRED
    - account Suspended / Deactivated -> session ended, 403 ACCOUNT_SUSPENDED / ACCOUNT_DEACTIVATED
    Otherwise the idle timer restarts (sliding expiry) and the request proceeds.
    """
    token = _bearer_token(request)
    if token is None:
        raise AppError(ErrorCode.UNAUTHENTICATED)

    auth_session = session.execute(
        select(AuthSession).where(AuthSession.token_hash == hash_token(token)).with_for_update()
    ).scalar_one_or_none()
    if auth_session is None:
        session.rollback()
        raise AppError(ErrorCode.UNAUTHENTICATED)
    if auth_session.ended_at is not None:
        # A session ended by suspension/deactivation (FR-OVAM-04.7, AC-OVAM-38) keeps answering
        # with that reason while the account is still restricted; otherwise it is simply over.
        code = None
        if auth_session.end_reason in (SessionEndReason.ACCOUNT_SUSPENDED.value, SessionEndReason.ACCOUNT_DEACTIVATED.value):
            owner = session.get(Account, auth_session.account_id)
            code = _REFUSED_AT_AUTH.get(owner.status, (None,))[0] if owner else None
        session.rollback()
        raise AppError(code or ErrorCode.UNAUTHENTICATED)

    now = utcnow()
    idle_limit = timedelta(minutes=get_platform_settings(session).session_idle_minutes)
    if now - auth_session.last_seen_at > idle_limit:
        end_session(session, auth_session, SessionEndReason.IDLE)
        session.commit()
        raise AppError(ErrorCode.SESSION_EXPIRED)

    account = session.get(Account, auth_session.account_id, populate_existing=True)
    if account is None:  # cannot happen: accounts are never deleted (GR-11)
        session.rollback()
        raise AppError(ErrorCode.UNAUTHENTICATED)

    refused = _REFUSED_AT_AUTH.get(account.status)
    if refused is not None:
        code, reason = refused
        end_session(session, auth_session, reason)
        session.commit()
        raise AppError(code)

    auth_session.last_seen_at = now
    session.commit()
    account_id_var.set(str(account.id))
    return Principal.of(account, auth_session.id)


# ---- 2-4. role, status gate, organization type ---------------------------------------------------------


def check_role(principal: Principal, roles: Iterable[Role]) -> None:
    if principal.role not in {r.value for r in roles}:
        raise AppError(ErrorCode.FORBIDDEN)


def check_status_gate(principal: Principal) -> None:
    """GR-01: only Approved accounts use platform features. Pending/Rejected see the status screen."""
    if principal.status in _NOT_APPROVED:
        raise AppError(ErrorCode.ACCOUNT_NOT_APPROVED)
    if principal.status != AccountStatus.APPROVED.value:  # Suspended/Deactivated never get this far
        raise AppError(ErrorCode.UNAUTHENTICATED)


def check_org_type(principal: Principal, org_types: Iterable[OrgType]) -> None:
    if principal.org_type not in {t.value for t in org_types}:
        raise AppError(ErrorCode.FORBIDDEN)


def access(
    *roles: Role,
    org_types: Iterable[OrgType] | None = None,
    approved: bool = True,
) -> Callable[..., Principal]:
    """One dependency running GR-02 steps 1-4 in order.

    access(Role.ADMIN)                                   — administrator endpoints (/admin/**)
    access(Role.ORG, org_types=[OrgType.DONATOR])        — e.g. /offers
    access(Role.ORG, Role.ADMIN, approved=False)         — /me, language, logout (status screen allowed)
    """
    allowed_roles = tuple(roles) or (Role.ORG, Role.ADMIN)
    allowed_types = tuple(org_types) if org_types is not None else None

    def dependency(principal: Principal = Depends(authenticate)) -> Principal:
        check_role(principal, allowed_roles)
        if approved:
            check_status_gate(principal)
        if allowed_types is not None:
            check_org_type(principal, allowed_types)
        return principal

    # What this dependency enforces, readable by the generated GR-02 test over the route list.
    dependency.gr02 = {"roles": allowed_roles, "org_types": allowed_types, "approved": approved}  # type: ignore[attr-defined]
    return dependency


# ---- 5. ownership / involvement --------------------------------------------------------------------------

M = TypeVar("M", bound=Base)


def load_owned(
    session: Session,
    model: type[M],
    row_id: uuid.UUID,
    principal: Principal,
    *,
    owner_columns: Iterable[str] = ("owner_id",),
    for_update: bool = False,
) -> M:
    """Load a row the caller owns or is involved in — filtered in the query itself (SD §13.2).

    Administrators read every record. Anything else -> 404 NOT_FOUND, so existence is not revealed.
    """
    stmt = select(model).where(model.id == row_id)  # type: ignore[attr-defined]
    if not principal.is_admin:
        conditions = [getattr(model, col) == principal.id for col in owner_columns]
        stmt = stmt.where(conditions[0] if len(conditions) == 1 else _or(conditions))
    if for_update:
        stmt = stmt.with_for_update()
    row = session.execute(stmt).scalar_one_or_none()
    if row is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return row


def owned_or_404(row: Any, principal: Principal, *, owner_columns: Iterable[str] = ("owner_id",)) -> Any:
    """Same rule for an already-loaded row (prefer load_owned)."""
    if row is None:
        raise AppError(ErrorCode.NOT_FOUND)
    if principal.is_admin or any(getattr(row, col) == principal.id for col in owner_columns):
        return row
    raise AppError(ErrorCode.NOT_FOUND)


def _or(conditions: list[Any]) -> Any:
    from sqlalchemy import or_

    return or_(*conditions)


# ---- 6. target state ------------------------------------------------------------------------------------


def require_state(current_status: str, allowed: Iterable[str]) -> None:
    """GR-02 last step: 409 INVALID_STATUS with current_status (an *effective* status, GR-09)."""
    if current_status not in set(allowed):
        raise AppError(ErrorCode.INVALID_STATUS, current_status=current_status)


# ---- GR-03 inside a transaction ----------------------------------------------------------------------------


def lock_account_for_update(session: Session, account_id: uuid.UUID) -> Account:
    """Lock the account first (GR-06 order) and re-read its status inside the transaction (GR-03).

    Raises the same codes as the request checks if the status changed since the request began.
    """
    account = lock_in_order(session, [(Account, account_id)])[(Account, account_id)]
    if account is None:
        raise AppError(ErrorCode.NOT_FOUND)
    if account.status in _REFUSED_AT_AUTH:
        raise AppError(_REFUSED_AT_AUTH[account.status][0])
    if account.status in _NOT_APPROVED:
        raise AppError(ErrorCode.ACCOUNT_NOT_APPROVED)
    return account
