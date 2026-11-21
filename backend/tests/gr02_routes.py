"""Test-only endpoints that exercise each GR-02 dependency. Mounted by conftest, never by the app."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth.models import OrgType, Role
from app.core.db import get_session
from app.core.files import StoredFile
from app.core.permissions import Principal, access, load_owned, require_state

router = APIRouter(prefix="/_test")


@router.get("/admin-only")
def admin_only(p: Principal = Depends(access(Role.ADMIN))) -> dict[str, str]:
    return {"ok": p.role}


@router.get("/org-approved")
def org_approved(p: Principal = Depends(access(Role.ORG))) -> dict[str, str]:
    return {"ok": p.status}


@router.get("/donator-only")
def donator_only(p: Principal = Depends(access(Role.ORG, org_types=[OrgType.DONATOR]))) -> dict[str, str]:
    return {"ok": str(p.org_type)}


@router.get("/files/{file_id}")
def owned_file(
    file_id: uuid.UUID,
    p: Principal = Depends(access(Role.ORG, Role.ADMIN)),
    session: Session = Depends(get_session),
) -> dict[str, str]:
    row = load_owned(session, StoredFile, file_id, p, owner_columns=("owner_account_id",))
    return {"id": str(row.id)}


@router.post("/files/{file_id}/act")
def act_on_file(
    file_id: uuid.UUID,
    p: Principal = Depends(access(Role.ORG)),
    session: Session = Depends(get_session),
) -> dict[str, str]:
    row = load_owned(session, StoredFile, file_id, p, owner_columns=("owner_account_id",), for_update=True)
    # Stand-in "status": a file whose purpose is LOCKED cannot be acted on.
    require_state(row.purpose, allowed={"OPEN"})
    return {"ok": "acted"}
