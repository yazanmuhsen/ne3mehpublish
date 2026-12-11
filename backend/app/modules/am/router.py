"""Module 2.11 routes (docs/contracts/am.md). The report queue reads (built read-only in 2.13) live here now."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated, Any

from fastapi import APIRouter, Body, Depends, Query
from sqlalchemy.orm import Session

from app.core.auth.models import Role
from app.core.db import get_session
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.modules.am import service
from app.modules.dcc.models import ReportStatus
from app.modules.orr import service as orr

router = APIRouter(tags=["administration (2.11)"])

admin = access(Role.ADMIN)
Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]
From = Annotated[date | None, Query(alias="from")]


@router.get("/admin/dashboard")
def dashboard(principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.dashboard(session, principal)


@router.get("/admin/monitoring")
def monitoring(from_: From = None, to: date | None = None, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.monitoring(session, from_, to)


@router.get("/admin/reports")
def list_reports(type: Annotated[str | None, Query(pattern="^(DONATION|REVIEW)$")] = None, status: ReportStatus | None = None,
                 page: Page = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return orr.list_reports(session, type, status.value if status else None, page)


@router.get("/admin/reports/{report_id}")
def get_report(report_id: uuid.UUID, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return orr.get_report(session, report_id)


class NoteIn(ApiModel):
    body: str | None = None


@router.post("/admin/reports/{report_id}/notes", status_code=201)
def add_note(report_id: uuid.UUID, body: NoteIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.add_note(session, principal.id, report_id, body.body)


@router.post("/admin/reports/{report_id}/investigate")
def investigate(report_id: uuid.UUID, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.investigate(session, principal.id, report_id)


class ResolveIn(ApiModel):
    resolution_text: str | None = None


@router.post("/admin/reports/{report_id}/resolve")
def resolve(report_id: uuid.UUID, body: ResolveIn, principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.resolve(session, principal.id, report_id, body.resolution_text)


@router.get("/admin/action-log")
def action_log(admin_id: uuid.UUID | None = None, action: Annotated[str | None, Query(max_length=60)] = None,
               target_type: Annotated[str | None, Query(max_length=40)] = None, target_id: uuid.UUID | None = None, from_: From = None,
               to: date | None = None, page: Page = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.action_log(session, admin_id, action, target_type, target_id, from_, to, page)


@router.get("/admin/settings")
def get_settings(_: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.get_settings(session)


@router.put("/admin/settings")
def put_settings(body: dict[str, Any] = Body(...), principal: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.update_settings(session, principal.id, body)


@router.get("/admin/settings/history")
def settings_history(page: Page = 1, _: Principal = Depends(admin), session: Session = Depends(get_session)) -> dict[str, Any]:
    return service.settings_history(session, page)
