"""Module 2.7 routes (docs/contracts/thc.md)."""

from __future__ import annotations

import uuid
from decimal import Decimal
from typing import Any

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import ApiModel
from app.modules.thc import service
from app.modules.thc.models import Answer

router = APIRouter(tags=["handoff (2.7)"])

party = access(Role.ORG, org_types=[OrgType.DONATOR, OrgType.RECEIVER])
admin = access(Role.ADMIN)


class ConfirmIn(ApiModel):
    answer: Answer
    received_quantity: Decimal | str | None = None
    note: str | None = None
    reason: str | None = None


@router.post("/donations/{match_id}/confirmations")
def confirm(match_id: uuid.UUID, body: ConfirmIn, principal: Principal = Depends(party), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.confirm(session, principal, match_id, body.answer.value, body.received_quantity, body.note, body.reason)


class ReasonIn(ApiModel):
    reason: str | None = None


@router.post("/admin/donations/{match_id}/under-review")
def under_review(match_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_under_review(session, principal, match_id, body.reason)


@router.post("/admin/donations/{match_id}/extend")
def extend(match_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_extend(session, principal, match_id, body.reason)


@router.post("/admin/donations/{match_id}/complete")
def complete(match_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_complete(session, principal, match_id, body.reason)


@router.post("/admin/donations/{match_id}/cancel")
def cancel(match_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_cancel(session, principal, match_id, body.reason)
