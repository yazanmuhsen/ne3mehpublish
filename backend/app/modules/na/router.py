"""Module 2.8 routes N1–N4 (docs/contracts/na.md). GR-02 steps 1–4 via `access(...)`; ownership
(recipient only, 404) in the service."""

from __future__ import annotations

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query, Response
from pydantic import Field
from sqlalchemy.orm import Session

from app.core.auth.models import Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.na import service
from app.modules.na.models import Platform

router = APIRouter(tags=["notifications (2.8)"])

# openapi status gates: device tokens ANY_STATUS; the center PENDING|REJECTED|APPROVED. Suspended and
# Deactivated accounts never pass authentication, so both are "any account that has a session".
any_account = access(Role.ORG, Role.ADMIN, approved=False)


class DeviceTokenIn(ApiModel):
    token: str = Field(min_length=10, max_length=4096)
    platform: Platform


@router.post("/me/device-tokens", status_code=204)
def register_device_token(
    body: DeviceTokenIn, principal: Principal = Depends(any_account), session: Session = Depends(get_session)
) -> Response:
    """N1 (PFR-NA-01): idempotent; linked to this session (removed at its logout, Q-15)."""
    service.register_device(session, principal, body.token, body.platform)
    return Response(status_code=204)


@router.get("/notifications")
def list_notifications(
    unread_only: bool = False,
    page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1,
    principal: Principal = Depends(any_account),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    """N2 (FR-NA-05): newest first, 20 per page, with the caller's unread count."""
    return service.list_notifications(session, principal, unread_only, page)


@router.post("/notifications/read-all", status_code=204)
def mark_all_read(principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> Response:
    """N4 (FR-NA-05)."""
    service.mark_all_read(session, principal)
    return Response(status_code=204)


@router.post("/notifications/{notification_id}/read", status_code=204)
def mark_read(
    notification_id: uuid.UUID, principal: Principal = Depends(any_account), session: Session = Depends(get_session)
) -> Response:
    """N3 (FR-NA-05): recipient only; anyone else's id → 404."""
    service.mark_read(session, principal, notification_id)
    return Response(status_code=204)
