"""Module 2.5 routes (docs/contracts/aidm.md). GR-02 steps 1–4 via `access(...)`; ownership (NOT_FOUND)
and target state in the service."""

from __future__ import annotations

import uuid
from typing import Annotated, Any, Literal

from fastapi import APIRouter, Body, Depends, Query
from pydantic import StrictInt
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.aidm import service
from app.modules.aidm.models import MatchStatus
from app.modules.dcm.models import Category

router = APIRouter(tags=["matching (2.5)"])

party = access(Role.ORG, org_types=[OrgType.DONATOR, OrgType.RECEIVER])
donor = access(Role.ORG, org_types=[OrgType.DONATOR])
receiver = access(Role.ORG, org_types=[OrgType.RECEIVER])
admin = access(Role.ADMIN)

Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]


@router.get("/matches/inbox")
def inbox(filter: Literal["NEEDS_RESPONSE", "WAITING", "CONFIRMED", "CLOSED"] = "NEEDS_RESPONSE", page: Page = 1,  # noqa: A002
          principal: Principal = Depends(party), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.inbox(session, principal, filter, page)


@router.get("/offers/{offer_id}/matches")
def offer_matches(offer_id: uuid.UUID, page: Page = 1, principal: Principal = Depends(donor),
                  session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.for_offer(session, principal, offer_id, page)


@router.get("/requests/{request_id}/matches")
def request_matches(request_id: uuid.UUID, page: Page = 1, principal: Principal = Depends(receiver),
                    session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.for_request(session, principal, request_id, page)


@router.get("/matches/{match_id}")
def match_detail(match_id: uuid.UUID, principal: Principal = Depends(party), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.detail(session, principal, match_id)


@router.post("/matches/{match_id}/accept")
def accept(match_id: uuid.UUID, principal: Principal = Depends(party), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.accept(session, principal, match_id)


class RejectIn(ApiModel):
    reason: str | None = None


@router.post("/matches/{match_id}/reject")
def reject(match_id: uuid.UUID, body: Annotated[RejectIn | None, Body()] = None, principal: Principal = Depends(party),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.reject(session, principal, match_id, body.reason if body else None)


@router.get("/browse/offers")
def browse(category: Category | None = None, page: Page = 1, principal: Principal = Depends(receiver),
           session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.browse(session, principal, category.value if category else None, page)


@router.get("/browse/offers/{offer_id}")
def browse_offer(offer_id: uuid.UUID, principal: Principal = Depends(receiver), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.browse_offer(session, principal, offer_id)


class WeightsIn(ApiModel):
    suitability: StrictInt
    quantity: StrictInt
    location: StrictInt
    availability: StrictInt
    urgency: StrictInt


class SettingsIn(ApiModel):
    weights: WeightsIn
    near_distance_km: StrictInt
    max_distance_km: StrictInt
    min_handoff_minutes: StrictInt
    min_score: StrictInt
    response_window_hours: StrictInt
    expected_version: StrictInt

    def values(self) -> dict[str, int]:
        return {**{f"weights.{k}": v for k, v in self.weights.model_dump().items()},
                **self.model_dump(exclude={"weights", "expected_version"})}


@router.get("/admin/matching-settings")
def get_settings(_: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.get_settings(session)


@router.put("/admin/matching-settings")
def put_settings(body: SettingsIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.put_settings(session, principal, body.values(), body.expected_version)


@router.get("/admin/matching-settings/history")
def settings_history(page: Page = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.settings_history(session, page)


@router.get("/admin/matches")
def admin_matches(status: MatchStatus | None = None, account_id: uuid.UUID | None = None, offer_id: uuid.UUID | None = None,
                  request_id: uuid.UUID | None = None, page: Page = 1, _: Principal = Depends(admin),
                  session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_list(session, status.value if status else None, account_id, offer_id, request_id, page)


@router.get("/admin/matches/{match_id}")
def admin_match(match_id: uuid.UUID, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.admin_detail(session, match_id)
