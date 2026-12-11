"""Module 2.3 routes (docs/contracts/aidie.md). GR-02 steps 1–4 via `access(...)`: ORG → Approved →
DONATOR (administrators are refused by role); ownership and state in the service."""

from __future__ import annotations

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query, Response
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from pydantic import Field
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.aidie import service
from app.modules.aidie.models import ExtractionStatus
from app.modules.dcm.router import OfferFieldsIn

router = APIRouter(tags=["AI extraction (2.3)"])

donator = access(Role.ORG, org_types=[OrgType.DONATOR])


class SubmitIn(ApiModel):
    client_request_id: uuid.UUID
    description: str | None = None  # length rules give the spec codes (C2), not a pydantic error


class DraftPatchIn(OfferFieldsIn):
    expected_version: int = Field(ge=1)


def _accepted(body: dict[str, Any], created: bool) -> JSONResponse:
    return JSONResponse(status_code=202 if created else 200, content=jsonable_encoder(body))


@router.post("/ai-extractions", status_code=202)
def submit(body: SubmitIn, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> JSONResponse:
    """1. FR-AIDIE-01: 202 PROCESSING at once; 200 with the stored extraction for a repeated client_request_id."""
    extraction, created = service.submit(session, principal, body.client_request_id, body.description)
    return _accepted({"extraction": extraction}, created)


@router.get("/ai-extractions")
def attention(
    status: ExtractionStatus | None = None, page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1,
    principal: Principal = Depends(donator), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """2. Needs attention (PROCESSING, FAILED, NO_ITEMS)."""
    if status == ExtractionStatus.COMPLETED:
        from app.core.errors import AppError, ErrorCode, FieldCode, FieldError

        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("status", FieldCode.INVALID_FORMAT)])
    return service.attention(session, principal, status, page)


@router.get("/ai-extractions/{extraction_id}")
def extraction(extraction_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """3. FR-AIDIE-05."""
    return service.extraction_detail(session, principal, extraction_id)


@router.delete("/ai-extractions/{extraction_id}", status_code=204)
def discard(extraction_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> Response:
    """4. BR-AIDIE-03: FAILED or NO_ITEMS only."""
    service.discard(session, principal, extraction_id)
    return Response(status_code=204)


@router.post("/ai-extractions/{extraction_id}/retry", status_code=202)
def retry(extraction_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """5. FR-AIDIE-06 Try again."""
    return {"extraction": service.retry(session, principal, extraction_id)}


@router.get("/drafts")
def drafts(page: Annotated[int, Query(ge=1, le=MAX_PAGE)] = 1, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """6. My drafts."""
    return service.list_drafts(session, principal, page)


@router.get("/drafts/{draft_id}")
def draft(draft_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """7. FR-AIDIE-03/04."""
    return service.draft_detail(session, principal, draft_id)


@router.patch("/drafts/{draft_id}")
def save_draft(draft_id: uuid.UUID, body: DraftPatchIn, principal: Principal = Depends(donator),
               session: Session = Depends(get_session)) -> dict[str, Any]:
    """8. FR-AIDIE-06: format checks only."""
    return service.save_draft(session, principal, draft_id, body.expected_version, body.as_data(only_set=True))


@router.delete("/drafts/{draft_id}")
def delete_draft(draft_id: uuid.UUID, principal: Principal = Depends(donator), session: Session = Depends(get_session)) -> dict[str, Any]:
    """9. PFR-AIDIE-01, FR-AIDIE-05."""
    return service.delete_draft(session, principal, draft_id)


@router.post("/drafts/{draft_id}/confirm")
def confirm_draft(draft_id: uuid.UUID, body: DraftPatchIn, principal: Principal = Depends(donator),
                  session: Session = Depends(get_session)) -> dict[str, Any]:
    """10. FR-AIDIE-03 / FR-DCM-05: all 2.2 creation rules; AVAILABLE with the same id."""
    return service.confirm_draft(session, principal, draft_id, body.expected_version, body.as_data(only_set=True))
