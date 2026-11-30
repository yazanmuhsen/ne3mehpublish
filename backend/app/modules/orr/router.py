"""Module 2.13 routes (docs/contracts/orr.md)."""

from __future__ import annotations

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import ApiModel
from app.modules.dcc.models import ReportStatus
from app.modules.orr import service

router = APIRouter(tags=["reviews (2.13)"])

party = access(Role.ORG, org_types=[OrgType.DONATOR, OrgType.RECEIVER])
org = access(Role.ORG)
org_or_admin = access(Role.ORG, Role.ADMIN)
admin = access(Role.ADMIN)

Page = Annotated[int, Query(ge=1)]


class ReviewIn(ApiModel):
    client_request_id: uuid.UUID
    overall_rating: Any = None
    quality_rating: Any = None
    condition_rating: Any = None
    freshness_rating: Any = None
    quantity_matched: bool | None = None
    communication_rating: Any = None
    coordination_rating: Any = None
    punctuality_rating: Any = None
    comment: str | None = None


@router.post("/donations/{match_id}/reviews", status_code=201)
def create_review(match_id: uuid.UUID, body: ReviewIn, principal: Principal = Depends(party), session: Session = Depends(get_session)) -> Any:
    out, created = service.create_review(session, principal, match_id, body.client_request_id, body.model_dump(exclude={"client_request_id"}))
    return JSONResponse(jsonable_encoder(out), status_code=201 if created else 200)


@router.get("/organizations/{account_id}/reviews")
def organization_reviews(account_id: uuid.UUID, page: Page = 1, principal: Principal = Depends(org_or_admin),
                         session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.organization_reviews(session, principal, account_id, page)


class ReportIn(ApiModel):
    client_request_id: uuid.UUID
    reason: str | None = None


@router.post("/reviews/{review_id}/reports", status_code=201)
def report_review(review_id: uuid.UUID, body: ReportIn, principal: Principal = Depends(org), session: Session = Depends(get_session)) -> Any:
    out, created = service.report_review(session, principal, review_id, body.client_request_id, body.reason)
    return JSONResponse(jsonable_encoder(out), status_code=201 if created else 200)


class ReasonIn(ApiModel):
    reason: str | None = None


@router.post("/admin/reviews/{review_id}/keep")
def keep(review_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.moderate(session, principal, review_id, "KEEP", body.reason)


@router.post("/admin/reviews/{review_id}/remove")
def remove(review_id: uuid.UUID, body: ReasonIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.moderate(session, principal, review_id, "REMOVE", body.reason)


@router.get("/admin/reports")
def list_reports(type: Annotated[str | None, Query(pattern="^(DONATION|REVIEW)$")] = None, status: ReportStatus | None = None,
                 page: Page = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.list_reports(session, type, status.value if status else None, page)


@router.get("/admin/reports/{report_id}")
def get_report(report_id: uuid.UUID, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.get_report(session, report_id)
