"""Module 2.15 routes (docs/contracts/oqst.md)."""

from __future__ import annotations

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.orm import Session

from app.core.auth.models import Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.oqst import service
from app.modules.oqst.models import TagCode

router = APIRouter(tags=["tags (2.15)"])

org_or_admin = access(Role.ORG, Role.ADMIN)
admin = access(Role.ADMIN)


@router.get("/tags")
def tags(_: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_tags(session)


class TagUpdateIn(ApiModel):
    mode: str
    criteria: dict[str, Any]
    expected_version: int


@router.put("/admin/tags/{code}")
def update_tag(code: TagCode, body: TagUpdateIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.update_tag(session, principal.id, code.value, body.mode, body.criteria, body.expected_version)


@router.get("/admin/tag-recommendations")
def recommendations(page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_recommendations(session, page)


@router.post("/admin/tag-recommendations/{rec_id}/approve")
def approve(rec_id: uuid.UUID, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.decide(session, principal.id, rec_id, approve=True)


@router.post("/admin/tag-recommendations/{rec_id}/dismiss")
def dismiss(rec_id: uuid.UUID, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.decide(session, principal.id, rec_id, approve=False)


class ReasonIn(ApiModel):
    reason: str | None = None


@router.post("/admin/accounts/{account_id}/tags/{code}/revoke", status_code=204)
def revoke(account_id: uuid.UUID, code: TagCode, body: ReasonIn, principal: Principal = Depends(admin),
           session: Session = Depends(get_session)) -> Response:
    service.revoke(session, principal.id, account_id, code.value, body.reason)
    return Response(status_code=204)


@router.post("/admin/accounts/{account_id}/tags/{code}/re-enable", status_code=204)
def re_enable(account_id: uuid.UUID, code: TagCode, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> Response:
    service.re_enable(session, principal.id, account_id, code.value)
    return Response(status_code=204)
