"""Module 2.10 routes (docs/contracts/itr.md)."""

from __future__ import annotations

import uuid
from datetime import date
from decimal import Decimal
from typing import Annotated, Any, Literal

from fastapi import APIRouter, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse, Response
from pydantic import Field
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access, check_org_type
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.dcm.models import Category
from app.modules.itr import service
from app.modules.itr.models import FactorKind

router = APIRouter(tags=["impact (2.10)"])

org = access(Role.ORG, org_types=[OrgType.DONATOR, OrgType.RECEIVER])
admin = access(Role.ADMIN)
_signed_in = access(Role.ORG, Role.ADMIN)


def org_or_admin(principal: Principal = Depends(_signed_in)) -> Principal:
    if not principal.is_admin:
        check_org_type(principal, [OrgType.DONATOR, OrgType.RECEIVER])
    return principal


From = Annotated[date | None, Query(alias="from")]


@router.get("/impact/me")
def my_impact(from_: From = None, to: date | None = None, principal: Principal = Depends(org),
              session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.my_impact(session, principal, from_, to)


@router.get("/admin/impact/overview")
def overview(from_: From = None, to: date | None = None, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.overview(session, from_, to)


class ReportIn(ApiModel):
    client_request_id: uuid.UUID
    scope: Literal["ORGANIZATION", "PLATFORM"] = "ORGANIZATION"
    from_: date | None = Field(default=None, alias="from")
    to: date | None = None
    format: Literal["PDF", "CSV"]


@router.post("/impact-reports", status_code=202)
def create_report(body: ReportIn, principal: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> Any:
    out, created = service.create_report(session, principal, body.client_request_id, body.scope, body.from_, body.to, body.format)
    return JSONResponse(jsonable_encoder(out), status_code=202 if created else 200)


@router.get("/impact-reports")
def list_reports(page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1, principal: Principal = Depends(org_or_admin),
                 session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_reports(session, principal, page)


@router.get("/impact-reports/{report_id}")
def get_report(report_id: uuid.UUID, principal: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.get_report(session, principal, report_id)


@router.get("/impact-reports/{report_id}/file")
def report_file(report_id: uuid.UUID, principal: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> Response:
    data, content_type, name = service.report_file(session, principal, report_id)
    return Response(data, media_type=content_type, headers={"Content-Disposition": f'attachment; filename="{name}"'})


@router.get("/admin/impact-factors")
def list_factors(kind: FactorKind | None = None, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_factors(session, kind.value if kind else None)


class FactorIn(ApiModel):
    kind: FactorKind
    name: str | None = None
    value: Decimal | None = None
    unit: str | None = None
    category: Category | None = None
    source: str | None = None
    effective_date: date | None = None


@router.post("/admin/impact-factors", status_code=201)
def add_factor(body: FactorIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.add_factor(session, principal, body.kind.value, body.name, body.value, body.unit,
                              body.category.value if body.category else None, body.source, body.effective_date)
