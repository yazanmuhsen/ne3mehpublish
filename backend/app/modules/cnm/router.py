"""Module 2.4 routes (docs/contracts/cnm.md). GR-02 steps 1–4 via `access(...)` (plus the organization
type for endpoints shared with administrators); ownership and target state in the service."""

from __future__ import annotations

import uuid
from datetime import date
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Body, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from pydantic import Field, StrictBool, field_validator
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.errors import AppError, ErrorCode
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.cnm import service
from app.modules.cnm.models import RequestStatus, Urgency
from app.modules.cnm.rules import RequestData
from app.modules.dcm.models import Category, Unit
from app.modules.dcm.router import WindowIn

router = APIRouter(tags=["requests (2.4)"])

receiver = access(Role.ORG, org_types=[OrgType.RECEIVER])
receiver_or_admin = access(Role.ORG, Role.ADMIN)


class HandlingRequiredIn(ApiModel):
    refrigerated: StrictBool = False
    sealed_packaging: StrictBool = False
    fits_passenger_car: StrictBool = False


class RequestFieldsIn(ApiModel):
    """Formats only; business rules (and their field codes) are in rules.check_request."""

    item_name: str | None = None
    category: Category | None = None
    quantity: Decimal | None = None
    unit: Unit | None = None
    urgency: Urgency | None = None
    needed_by: date | None = None
    open_until: date | None = None
    notes: str | None = None
    address_text: str | None = None
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    handling_required: HandlingRequiredIn | None = None
    collection_windows: list[WindowIn] | None = None

    @field_validator("quantity")
    @classmethod
    def _finite(cls, v: Decimal | None) -> Decimal | None:
        if v is not None and not v.is_finite():
            raise ValueError("not a number")
        return v

    def as_data(self, only_set: bool) -> dict[str, Any]:
        """RequestData keyword values: every field (create) or only the fields sent (edit)."""
        sent = self.model_fields_set if only_set else set(type(self).model_fields)
        out: dict[str, Any] = {}
        for name in ("item_name", "quantity", "needed_by", "open_until", "notes", "address_text", "latitude", "longitude"):
            if name in sent:
                out[name] = getattr(self, name)
        for name in ("category", "unit"):
            if name in sent:
                v = getattr(self, name)
                out[name] = v.value if v is not None else None
        if "urgency" in sent or not only_set:
            out["urgency"] = (self.urgency or Urgency.LOW).value  # default LOW (FR-CNM-06)
        if "handling_required" in sent or not only_set:
            h = self.handling_required or HandlingRequiredIn()
            keys = h.model_fields_set if (only_set and self.handling_required is not None) else set(HandlingRequiredIn.model_fields)
            for key in keys:
                out[f"req_{key}"] = getattr(h, key)
        if "collection_windows" in sent:
            out["windows"] = tuple(w.data() for w in (self.collection_windows or []))
        return out


class RequestCreateIn(RequestFieldsIn):
    client_request_id: uuid.UUID


class RequestPatchIn(RequestFieldsIn):
    expected_version: int = Field(ge=1)


class CloseIn(ApiModel):
    reason: str | None = None


def _receiver_unless_admin(principal: Principal) -> None:
    """GR-02 step 4 for endpoints shared with administrators: organizations must be Receivers."""
    if not principal.is_admin and principal.org_type != OrgType.RECEIVER.value:
        raise AppError(ErrorCode.FORBIDDEN)


@router.post("/requests", status_code=201)
def create_request(body: RequestCreateIn, principal: Principal = Depends(receiver), session: Session = Depends(get_session)) -> Any:
    """1. FR-CNM-01..03, 06. 201 on create; 200 with the stored request for a repeated client_request_id."""
    req, created = service.create(session, principal, body.client_request_id, RequestData(**body.as_data(only_set=False)))
    if created:
        return {"request": req}
    return JSONResponse(status_code=200, content=jsonable_encoder({"request": req}))


@router.get("/requests/mine")
def my_requests(
    status: RequestStatus | None = None, page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1,
    principal: Principal = Depends(receiver), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """2. PFR-CNM-01."""
    return service.list_mine(session, principal, status, page)


@router.get("/requests/{request_id}")
def request_detail(request_id: uuid.UUID, principal: Principal = Depends(receiver_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    """3. Owner, or an administrator for any request."""
    _receiver_unless_admin(principal)
    return {"request": service.detail(session, principal, request_id)}


@router.patch("/requests/{request_id}")
def edit_request(request_id: uuid.UUID, body: RequestPatchIn, principal: Principal = Depends(receiver), session: Session = Depends(get_session)) -> dict[str, Any]:
    """4. FR-CNM-04 edit."""
    return service.update(session, principal, request_id, body.expected_version, body.as_data(only_set=True))


@router.post("/requests/{request_id}/close")
def close_request(
    request_id: uuid.UUID, body: Annotated[CloseIn | None, Body()] = None,
    principal: Principal = Depends(receiver), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """5. FR-CNM-04 close (T6/T7)."""
    return service.close(session, principal, request_id, body.reason if body else None)


@router.get("/requests/{request_id}/history")
def request_history(request_id: uuid.UUID, principal: Principal = Depends(receiver_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    """6. PFR-CNM-01."""
    _receiver_unless_admin(principal)
    return service.history(session, principal, request_id)
