"""Module 2.14 routes (docs/contracts/ora.md)."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.orm import Session

from app.core.auth.models import Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.ora import service
from app.modules.ora.models import PlacementLabel

router = APIRouter(tags=["recognition (2.14)"])

org = access(Role.ORG)
org_or_admin = access(Role.ORG, Role.ADMIN)
admin = access(Role.ADMIN)

From = Annotated[date | None, Query(alias="from")]
Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]


@router.get("/recognition/top-contributors")
def top_contributors(period: str, from_: From = None, to: date | None = None, _: Principal = Depends(org_or_admin),
                     session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.top_contributors(session, period, from_, to)


@router.get("/placements/active")
def active(_: Principal = Depends(org), session: Session = Depends(get_session)) -> dict[str, Any]:
    return {"placements": service.active_placements(session)}


@router.get("/admin/placements")
def list_placements(include_ended: bool = False, page: Page = 1, _: Principal = Depends(admin),
                    session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_placements(session, include_ended, page)


class PlacementIn(ApiModel):
    organization_id: uuid.UUID | None = None
    label: PlacementLabel
    start_date: date | None = None
    end_date: date | None = None
    expected_version: int | None = None


@router.post("/admin/placements", status_code=201)
def create(body: PlacementIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.create_placement(session, principal.id, body.organization_id, body.label.value, body.start_date, body.end_date)


@router.patch("/admin/placements/{placement_id}")
def update(placement_id: uuid.UUID, body: PlacementIn, principal: Principal = Depends(admin),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.update_placement(session, principal.id, placement_id, body.label.value, body.start_date, body.end_date,
                                    body.expected_version)


@router.delete("/admin/placements/{placement_id}", status_code=204)
def remove(placement_id: uuid.UUID, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> Response:
    service.remove_placement(session, principal.id, placement_id)
    return Response(status_code=204)


@router.get("/admin/placements/suggestions")
def suggestions(_: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.suggestions(session)
