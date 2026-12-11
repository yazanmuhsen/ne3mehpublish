"""Module 2.16 routes (docs/contracts/usvr.md)."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated, Any

from fastapi import APIRouter, Body, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.usvr import service
from app.modules.usvr.models import ApplicationStatus, OpportunityStatus

router = APIRouter(tags=["volunteering (2.16)"])

charity = access(Role.ORG, org_types=[OrgType.RECEIVER])
provider = access(Role.ORG, org_types=[OrgType.VOLUNTEER_PROVIDER])
_viewer = access(Role.ORG, Role.ADMIN)
admin = access(Role.ADMIN)
Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]


def charity_provider_or_admin(principal: Principal = Depends(_viewer)) -> Principal:
    from app.core.permissions import check_org_type

    if not principal.is_admin:
        check_org_type(principal, [OrgType.RECEIVER, OrgType.VOLUNTEER_PROVIDER])
    return principal


def charity_or_admin(principal: Principal = Depends(_viewer)) -> Principal:
    from app.core.permissions import check_org_type

    if not principal.is_admin:
        check_org_type(principal, [OrgType.RECEIVER])
    return principal


def _created(out: dict[str, Any], created: bool) -> JSONResponse:
    return JSONResponse(jsonable_encoder(out), status_code=201 if created else 200)


@router.post("/opportunities", status_code=201)
def create(body: dict[str, Any] = Body(...), principal: Principal = Depends(charity), session: Session = Depends(get_session)) -> Any:
    crid = body.pop("client_request_id", None)
    if crid is None:
        from app.core.errors import AppError, ErrorCode, FieldError

        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("client_request_id", "FIELD_REQUIRED")])
    return _created(*service.create(session, principal, uuid.UUID(str(crid)), body))


@router.get("/opportunities")
def browse(q: Annotated[str | None, Query(max_length=100)] = None, from_: Annotated[date | None, Query(alias="from")] = None,
           to: date | None = None, max_distance_km: Annotated[int | None, Query(ge=1, le=200)] = None, page: Page = 1,
           principal: Principal = Depends(provider), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.browse(session, principal, q, from_, to, max_distance_km, page)


@router.get("/opportunities/mine")
def mine(status: OpportunityStatus | None = None, page: Page = 1, principal: Principal = Depends(charity),
         session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.mine(session, principal, status.value if status else None, page)


@router.get("/opportunities/{opportunity_id}")
def get(opportunity_id: uuid.UUID, principal: Principal = Depends(charity_provider_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.get(session, principal, opportunity_id)


@router.patch("/opportunities/{opportunity_id}")
def update(opportunity_id: uuid.UUID, body: dict[str, Any] = Body(...), principal: Principal = Depends(charity),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.update(session, principal, opportunity_id, body)


class ReasonIn(ApiModel):
    reason: str | None = None


@router.post("/opportunities/{opportunity_id}/cancel")
def cancel(opportunity_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(charity), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.cancel(session, principal, opportunity_id, body.reason)


class AttendanceItem(ApiModel):
    application_id: uuid.UUID
    attended_count: int


class CompleteIn(ApiModel):
    attendance: list[AttendanceItem]


@router.post("/opportunities/{opportunity_id}/complete")
def complete(opportunity_id: uuid.UUID, body: CompleteIn, principal: Principal = Depends(charity), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.complete(session, principal, opportunity_id, [x.model_dump() for x in body.attendance])


@router.get("/opportunities/{opportunity_id}/applications")
def applications(opportunity_id: uuid.UUID, page: Page = 1, principal: Principal = Depends(charity_or_admin),
                 session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.applications(session, principal, opportunity_id, page)


@router.post("/opportunities/{opportunity_id}/applications", status_code=201)
def apply(opportunity_id: uuid.UUID, body: dict[str, Any] = Body(...), principal: Principal = Depends(provider),
          session: Session = Depends(get_session)) -> Any:
    crid = body.pop("client_request_id", None)
    if crid is None:
        from app.core.errors import AppError, ErrorCode, FieldError

        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("client_request_id", "FIELD_REQUIRED")])
    return _created(*service.apply(session, principal, opportunity_id, uuid.UUID(str(crid)), body))


@router.get("/applications/mine")
def my_applications(status: ApplicationStatus | None = None, page: Page = 1, principal: Principal = Depends(provider),
                    session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.my_applications(session, principal, status.value if status else None, page)


class AcceptIn(ApiModel):
    confirm_over_capacity: bool = False


@router.post("/applications/{application_id}/accept")
def accept(application_id: uuid.UUID, body: AcceptIn, principal: Principal = Depends(charity), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.decide(session, principal, application_id, accept=True, confirm_over_capacity=body.confirm_over_capacity)


@router.post("/applications/{application_id}/reject")
def reject(application_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(charity), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.decide(session, principal, application_id, accept=False, reason=body.reason)


@router.post("/applications/{application_id}/withdraw")
def withdraw(application_id: uuid.UUID, principal: Principal = Depends(provider), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.withdraw(session, principal, application_id)


@router.get("/admin/opportunities")
def admin_list(status: OpportunityStatus | None = None, charity_id: uuid.UUID | None = None, page: Page = 1, _: Principal = Depends(admin),
               session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_list(session, status.value if status else None, charity_id, page)
