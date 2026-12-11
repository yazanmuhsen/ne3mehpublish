"""Module 2.6 routes (docs/contracts/dcc.md). GR-02 steps 1–4 via `access(...)`; ownership and state in the service."""

from __future__ import annotations

import re
import uuid
from datetime import date, time
from typing import Annotated, Any, Literal

from fastapi import APIRouter, Depends, Query
from fastapi.responses import JSONResponse
from fastapi.encoders import jsonable_encoder
from pydantic import StrictInt
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.errors import AppError, ErrorCode, FieldError
from app.core.permissions import Principal, access, check_org_type
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.dcc import service
from app.modules.dcc.models import ProblemType, TransportMethod
from app.modules.dcm.models import Category, OfferStatus

router = APIRouter(tags=["donations (2.6)"])

_signed_in = access(Role.ORG, Role.ADMIN)


def org_or_admin(principal: Principal = Depends(_signed_in)) -> Principal:
    """GR-02 step 4 for organizations only: Donators and Receivers; administrators pass."""
    if not principal.is_admin:
        check_org_type(principal, [OrgType.DONATOR, OrgType.RECEIVER])
    return principal

Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]
_HHMM = re.compile(r"^([01][0-9]|2[0-3]):[0-5][0-9]$")


@router.get("/donations")
def donations(view: Literal["ACTIVE", "COMPLETED", "CANCELLED"] = "ACTIVE", under_review: bool = False, page: Page = 1,
              category: Category | None = None, offer_status: OfferStatus | None = None,
              from_: Annotated[date | None, Query(alias="from")] = None, to: date | None = None,
              sort: Literal["confirmed_at_desc", "confirmed_at_asc"] = "confirmed_at_desc", account_id: uuid.UUID | None = None,
              principal: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    """FR-DHT-01…05: donation history (2.9)."""
    filters = service.HistoryFilters(category=category.value if category else None, offer_status=offer_status.value if offer_status else None,
                                     date_from=from_, date_to=to, ascending=sort == "confirmed_at_asc", account_id=account_id)
    return service.list_donations(session, principal, view, page, under_review, filters)


@router.get("/donations/{match_id}")
def donation(match_id: uuid.UUID, principal: Principal = Depends(org_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.detail(session, principal, match_id)


@router.get("/donations/{match_id}/messages")
def messages(match_id: uuid.UUID, page: Page = 1, principal: Principal = Depends(org_or_admin),
             session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.messages(session, principal, match_id, page)


class MessageIn(ApiModel):
    client_request_id: uuid.UUID
    body: str


@router.post("/donations/{match_id}/messages", status_code=201)
def post_message(match_id: uuid.UUID, body: MessageIn, principal: Principal = Depends(org_or_admin),
                 session: Session = Depends(get_session)) -> Any:
    out, created = service.post_message(session, principal, match_id, body.client_request_id, body.body)
    return JSONResponse(jsonable_encoder({"message": out}), status_code=201 if created else 200)


class ProposalIn(ApiModel):
    transport_method: TransportMethod
    date: date
    start_time: str
    location_text: str | None = None
    notes: str | None = None
    expected_version: StrictInt | None = None

    def time_value(self) -> time:
        if not _HHMM.match(self.start_time):
            raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("start_time", "INVALID_FORMAT")])
        h, m = self.start_time.split(":")
        return time(int(h), int(m))


@router.post("/donations/{match_id}/arrangement/proposals")
def propose(match_id: uuid.UUID, body: ProposalIn, principal: Principal = Depends(org_or_admin),
            session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.propose(session, principal, match_id, body.transport_method.value, body.date, body.time_value(), body.location_text,
                           body.notes, body.expected_version)


class VersionIn(ApiModel):
    expected_version: StrictInt


class RejectIn(VersionIn):
    reason: str | None = None


@router.post("/donations/{match_id}/arrangement/accept")
def accept(match_id: uuid.UUID, body: VersionIn, principal: Principal = Depends(org_or_admin),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.accept(session, principal, match_id, body.expected_version)


@router.post("/donations/{match_id}/arrangement/reject")
def reject(match_id: uuid.UUID, body: RejectIn, principal: Principal = Depends(org_or_admin),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.reject(session, principal, match_id, body.expected_version, body.reason)


class ContactIn(ApiModel):
    name: str
    phone: str


@router.put("/donations/{match_id}/handoff-contact")
def handoff_contact(match_id: uuid.UUID, body: ContactIn, principal: Principal = Depends(org_or_admin),
                    session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.set_contact(session, principal, match_id, body.name, body.phone)


class ReportIn(ApiModel):
    client_request_id: uuid.UUID
    problem_type: ProblemType
    description: str


@router.post("/donations/{match_id}/reports", status_code=201)
def report(match_id: uuid.UUID, body: ReportIn, principal: Principal = Depends(org_or_admin),
           session: Session = Depends(get_session)) -> Any:
    out, created = service.report(session, principal, match_id, body.client_request_id, body.problem_type.value, body.description)
    return JSONResponse(jsonable_encoder(out), status_code=201 if created else 200)
