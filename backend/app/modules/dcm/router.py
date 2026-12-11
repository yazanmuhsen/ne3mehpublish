"""Module 2.2 routes (docs/contracts/dcm.md). GR-02 steps 1–4 via `access(...)` (plus the organization
type for endpoints shared with administrators); ownership and target state in the service."""

from __future__ import annotations

import uuid
from datetime import date, time
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Body, Depends, Query, Request, Response
from fastapi.responses import FileResponse, JSONResponse
from fastapi.encoders import jsonable_encoder
from pydantic import Field, StrictBool, field_validator
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.errors import AppError, ErrorCode
from app.core.files import FileKind, get_file_store, receive_upload
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.dcm import service
from app.modules.dcm.models import Category, OfferStatus, Unit
from app.modules.dcm.rules import OfferData, WindowData

router = APIRouter(tags=["offers (2.2)"])

donator = access(Role.ORG, org_types=[OrgType.DONATOR])
donator_or_admin = access(Role.ORG, Role.ADMIN)
viewer = access(Role.ORG, Role.ADMIN)

HHMM = r"^([01][0-9]|2[0-3]):[0-5][0-9]$"


class WindowIn(ApiModel):
    date: date
    start_time: str = Field(pattern=HHMM)
    end_time: str = Field(pattern=HHMM)

    def data(self) -> WindowData:
        return WindowData(self.date, time.fromisoformat(self.start_time), time.fromisoformat(self.end_time))


class HandlingIn(ApiModel):
    refrigerated: StrictBool | None = None
    sealed_packaging: StrictBool | None = None
    fits_passenger_car: StrictBool | None = None


class OfferFieldsIn(ApiModel):
    """Formats only; business rules (and their field codes) are in rules.check_offer."""

    item_name: str | None = None
    category: Category | None = None
    quantity: Decimal | None = None
    unit: Unit | None = None
    expiry_date: date | None = None
    availability_start: date | None = None
    availability_end: date | None = None
    notes: str | None = None
    pickup_address_text: str | None = None
    pickup_latitude: float | None = Field(default=None, ge=-90, le=90)
    pickup_longitude: float | None = Field(default=None, ge=-180, le=180)
    handling: HandlingIn | None = None
    collection_windows: list[WindowIn] | None = None

    @field_validator("quantity")
    @classmethod
    def _finite(cls, v: Decimal | None) -> Decimal | None:
        if v is not None and not v.is_finite():
            raise ValueError("not a number")
        return v

    def as_data(self, only_set: bool) -> dict[str, Any]:
        """OfferData keyword values: every field (create) or only the fields sent (edit)."""
        sent = self.model_fields_set if only_set else set(type(self).model_fields)
        out: dict[str, Any] = {}
        for name in ("item_name", "quantity", "expiry_date", "availability_start", "availability_end", "notes",
                     "pickup_address_text", "pickup_latitude", "pickup_longitude"):
            if name in sent:
                out[name] = getattr(self, name)
        for name in ("category", "unit"):
            if name in sent:
                v = getattr(self, name)
                out[name] = v.value if v is not None else None
        if "handling" in sent:
            h = self.handling or HandlingIn()
            keys = h.model_fields_set if (only_set and self.handling is not None) else set(HandlingIn.model_fields)
            for key in keys:
                out[f"handling_{key}"] = getattr(h, key)
        if "collection_windows" in sent:
            out["windows"] = tuple(w.data() for w in (self.collection_windows or []))
        return out


class OfferCreateIn(OfferFieldsIn):
    client_request_id: uuid.UUID


class OfferPatchIn(OfferFieldsIn):
    expected_version: int = Field(ge=1)


class CancelIn(ApiModel):
    reason: str | None = None


# ---- endpoints ---------------------------------------------------------------------------------------------


@router.post("/offers", status_code=201)
def create_offer(body: OfferCreateIn, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> Any:
    """1. FR-DCM-01..03. 201 on create; 200 with the stored offer for a repeated client_request_id."""
    offer, created = service.create(session, principal, body.client_request_id, OfferData(**body.as_data(only_set=False)))
    if created:
        return {"offer": offer}
    return JSONResponse(status_code=200, content=jsonable_encoder({"offer": offer}))


@router.get("/offers/mine")
def my_offers(
    status: OfferStatus | None = None, page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1,
    principal: Principal = Depends(donator), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """2. PFR-DCM-01."""
    if status == OfferStatus.DRAFT:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[service.FieldError("status", "INVALID_FORMAT")])
    return service.list_mine(session, principal, status, page)


def _donator_unless_admin(principal: Principal) -> None:
    """GR-02 step 4 for endpoints shared with administrators: organizations must be Donators."""
    if not principal.is_admin and principal.org_type != OrgType.DONATOR.value:
        raise AppError(ErrorCode.FORBIDDEN)


@router.get("/offers/{offer_id}")
def offer_detail(offer_id: uuid.UUID, principal: Principal = Depends(donator_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    """3. Owner, or an administrator for any non-Draft offer."""
    _donator_unless_admin(principal)
    return {"offer": service.detail(session, principal, offer_id)}


@router.patch("/offers/{offer_id}")
def edit_offer(offer_id: uuid.UUID, body: OfferPatchIn, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """4. FR-DCM-04."""
    patch = body.as_data(only_set=True)
    return service.update(session, principal, offer_id, body.expected_version, patch)


@router.post("/offers/{offer_id}/cancel")
def cancel_offer(
    offer_id: uuid.UUID, body: Annotated[CancelIn | None, Body()] = None,
    principal: Principal = Depends(donator), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """5. FR-DCM-04 T6/T9."""
    return service.cancel(session, principal, offer_id, body.reason if body else None)


@router.post("/offers/{offer_id}/photos", status_code=201)
async def add_offer_photo(
    offer_id: uuid.UUID, request: Request, principal: Principal = Depends(donator), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """6. FR-DCM-07: JPG/PNG ≤ 5 MB (GR-12)."""
    service.check_photo_target(session, principal, offer_id)  # ownership and state before receiving the file
    received = await receive_upload(request, FileKind.IMAGE, field_name="file")
    return {"photo": service.add_photo(session, principal, offer_id, received)}


@router.delete("/offers/{offer_id}/photos/{photo_id}", status_code=204)
def remove_offer_photo(
    offer_id: uuid.UUID, photo_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session),
) -> Response:
    """7."""
    service.remove_photo(session, principal, offer_id, photo_id)
    return Response(status_code=204)


@router.get("/offers/{offer_id}/photos/{photo_id}/file")
def offer_photo_file(
    offer_id: uuid.UUID, photo_id: uuid.UUID, principal: Principal = Depends(viewer), session: Session = Depends(get_session),
) -> FileResponse:
    """8. PFR-DCM-02: owner, administrators, or an allowed Receiver."""
    if not principal.is_admin and principal.org_type not in (OrgType.DONATOR.value, OrgType.RECEIVER.value):
        raise AppError(ErrorCode.FORBIDDEN)
    stored = service.photo_file(session, principal, offer_id, photo_id)
    return FileResponse(get_file_store().path_for(stored.storage_key), media_type=stored.content_type)


@router.get("/offers/{offer_id}/history")
def offer_history(offer_id: uuid.UUID, principal: Principal = Depends(donator_or_admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    """9. PFR-DCM-01."""
    _donator_unless_admin(principal)
    return service.history(session, principal, offer_id)
