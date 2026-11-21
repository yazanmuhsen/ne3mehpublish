from __future__ import annotations

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.core.auth import service
from app.core.auth.models import Role
from app.core.auth.schemas import LanguageIn, LoginIn, LoginOut, MeOut
from app.core.db import get_session
from app.core.permissions import Principal, access

router = APIRouter(tags=["auth"])

# /me, language and logout are open to Pending/Rejected accounts (status screen, SD §10.2).
any_account = access(Role.ORG, Role.ADMIN, approved=False)


@router.post("/auth/login", response_model=LoginOut)
def login(body: LoginIn, session: Session = Depends(get_session)) -> LoginOut:
    token, account = service.login(session, body.email, body.password)
    return LoginOut(token=token, account=MeOut.of(account))


@router.post("/auth/logout", status_code=204)
def logout(principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> Response:
    service.logout(session, principal)
    return Response(status_code=204)


@router.get("/me", response_model=MeOut)
def me(principal: Principal = Depends(any_account)) -> MeOut:
    return MeOut.of(principal.account)


@router.put("/me/language", response_model=MeOut)
def set_language(
    body: LanguageIn, principal: Principal = Depends(any_account), session: Session = Depends(get_session)
) -> MeOut:
    return MeOut.of(service.set_language(session, principal, body.language))
