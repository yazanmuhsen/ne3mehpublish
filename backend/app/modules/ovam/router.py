"""Module 2.1 routes (docs/contracts/ovam.md, endpoint numbers as in the module file).

GR-02 steps 1–4 are declared with `access(...)`; ownership and target state run in the service.
"""

from __future__ import annotations

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Body, Depends, Query, Request, Response
from fastapi.responses import FileResponse
from pydantic import Field
from sqlalchemy.orm import Session

from app.core.auth import service as auth_service
from app.core.auth.models import AccountStatus, Category, Language, OrgType, Role
from app.core.db import get_session
from app.core.errors import AppError, ErrorCode
from app.core.files import FileKind, StoredFile, get_file_store, receive_form, receive_upload
from app.core.permissions import Principal, access
from app.core.schemas import MAX_PAGE, ApiModel
from app.core.settings import get_platform_settings
from app.modules.ovam import service
from app.modules.ovam.models import ChangeRequestStatus
from app.modules.ovam.rate_limit import check_rate_limit
from app.modules.ovam.views import account_out, session_out

router = APIRouter(tags=["accounts (2.1)"])

any_account = access(Role.ORG, Role.ADMIN, approved=False)  # endpoints 3, 6 and language
org_any_status = access(Role.ORG, approved=False)  # the service applies the module's gates
org_approved = access(Role.ORG)
admin_only = access(Role.ADMIN)

Page = Annotated[int, Query(ge=1, le=MAX_PAGE)]


def _client_ip(request: Request) -> str:
    return request.client.host if request.client else "unknown"


def _file(row: StoredFile) -> FileResponse:
    return FileResponse(get_file_store().path_for(row.storage_key), media_type=row.content_type)


class LoginIn(ApiModel):
    email: str = Field(min_length=1, max_length=254)
    password: str = Field(min_length=1, max_length=200)


class ResetRequestIn(ApiModel):
    email: str | None = None


class ResetConfirmIn(ApiModel):
    token: str | None = None
    new_password: str | None = None


class LanguageIn(ApiModel):
    preferred_language: Language


# ---- public ----------------------------------------------------------------------------------------


@router.post("/auth/register", status_code=201)
async def register(request: Request, session: Session = Depends(get_session)) -> dict[str, Any]:
    """1. Register (multipart). Rate-limited (SD ED-13)."""
    check_rate_limit(f"ip:{_client_ip(request)}")
    form = await receive_form(request, FileKind.DOCUMENT, file_field="document")
    try:
        check_rate_limit(f"email:{(form.fields.get('email') or '').strip().lower()}")
    except AppError:
        form.discard()
        raise
    account, token = service.register(session, form)
    idle = get_platform_settings(session).session_idle_minutes
    return {"account": account_out(session, account), "session": session_out(token, idle)}


@router.post("/auth/login")
def login(body: LoginIn, request: Request, session: Session = Depends(get_session)) -> dict[str, Any]:
    """2. Log in (lockout FR-OVAM-04.2)."""
    check_rate_limit(f"ip:{_client_ip(request)}", f"email:{body.email.strip().lower()}")
    account, token = service.login(session, body.email, body.password)
    idle = get_platform_settings(session).session_idle_minutes
    return {"session": session_out(token, idle), "account": account_out(session, account)}


@router.post("/auth/password-reset/request", status_code=202)
def password_reset_request(body: ResetRequestIn, request: Request, session: Session = Depends(get_session)) -> dict[str, Any]:
    """4. Always 202, registered or not."""
    check_rate_limit(f"ip:{_client_ip(request)}", f"email:{(body.email or '').strip().lower()}")
    service.request_password_reset(session, body.email or "")
    return {}


@router.post("/auth/password-reset/confirm", status_code=204)
def password_reset_confirm(body: ResetConfirmIn, session: Session = Depends(get_session)) -> Response:
    """5. Set a new password with the token."""
    service.confirm_password_reset(session, body.token, body.new_password)
    return Response(status_code=204)


# ---- own account ----------------------------------------------------------------------------------------


@router.post("/auth/logout", status_code=204)
def logout(principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> Response:
    """3. Ends this session only."""
    auth_service.logout(session, principal)
    return Response(status_code=204)


@router.get("/me")
def me(principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> dict[str, Any]:
    """6."""
    return {"account": account_out(session, principal.account)}


@router.put("/me/language", status_code=204)
def set_language(body: LanguageIn, principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> Response:
    """FR-BIA-03 (also for administrators, C2)."""
    auth_service.set_language(session, principal, body.preferred_language)
    return Response(status_code=204)


@router.patch("/me")
def update_profile(
    body: Annotated[dict[str, Any], Body()], principal: Principal = Depends(org_any_status), session: Session = Depends(get_session)
) -> dict[str, Any]:
    """7. Field table per status and category."""
    return {"account": service.update_profile(session, principal, body)}


@router.put("/me/logo")
async def replace_logo(request: Request, principal: Principal = Depends(org_any_status), session: Session = Depends(get_session)) -> dict[str, Any]:
    """8. JPG/PNG ≤ 5 MB."""
    if principal.status not in (AccountStatus.APPROVED.value, AccountStatus.REJECTED.value):
        raise AppError("NOT_EDITABLE_IN_STATUS")
    received = await receive_upload(request, FileKind.IMAGE, field_name="file")
    return {"logo_url": service.replace_logo(session, principal, received)}


@router.put("/me/document")
async def replace_document(request: Request, principal: Principal = Depends(org_any_status), session: Session = Depends(get_session)) -> dict[str, Any]:
    """9. Rejected only."""
    if principal.status != AccountStatus.REJECTED.value:
        raise AppError("NOT_EDITABLE_IN_STATUS")
    received = await receive_upload(request, FileKind.DOCUMENT, field_name="file")
    service.replace_document(session, principal, received)
    return {"has_document": True}


@router.post("/me/resubmit")
def resubmit(principal: Principal = Depends(org_any_status), session: Session = Depends(get_session)) -> dict[str, Any]:
    """10. Rejected → Pending."""
    return {"account": service.resubmit(session, principal)}


@router.post("/me/change-requests", status_code=201)
async def submit_change_request(request: Request, principal: Principal = Depends(org_approved), session: Session = Depends(get_session)) -> dict[str, Any]:
    """20. Not for Independent volunteers (FORBIDDEN)."""
    if principal.category == Category.INDEPENDENT_VOLUNTEER.value:
        raise AppError(ErrorCode.FORBIDDEN)
    form = await receive_form(request, FileKind.DOCUMENT, file_field="document")
    return {"change_request": service.submit_change_request(session, principal, form)}


@router.delete("/me/change-requests/current", status_code=204)
def cancel_change_request(principal: Principal = Depends(org_approved), session: Session = Depends(get_session)) -> Response:
    """21."""
    service.cancel_change_request(session, principal)
    return Response(status_code=204)


# ---- public profile ---------------------------------------------------------------------------------------


@router.get("/organizations/{account_id}")
def organization(account_id: uuid.UUID, principal: Principal = Depends(org_approved), session: Session = Depends(get_session)) -> dict[str, Any]:
    """11."""
    return {"organization": service.public_profile(session, account_id)}


@router.get("/organizations/{account_id}/logo")
def organization_logo(account_id: uuid.UUID, principal: Principal = Depends(any_account), session: Session = Depends(get_session)) -> FileResponse:
    return _file(service.logo_file(session, principal, account_id))


# ---- administrator ----------------------------------------------------------------------------------------


@router.get("/admin/accounts")
def admin_accounts(
    status: AccountStatus | None = None, page: Page = 1, q: Annotated[str | None, Query(max_length=100)] = None,
    org_type: OrgType | None = None, category: Category | None = None,
    principal: Principal = Depends(admin_only), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """12 (+ 2.11 search: q, org_type, category)."""
    return service.admin_accounts(session, status, page, q, org_type.value if org_type else None, category.value if category else None)


@router.get("/admin/accounts/{account_id}")
def admin_account(account_id: uuid.UUID, principal: Principal = Depends(admin_only), session: Session = Depends(get_session)) -> dict[str, Any]:
    """13."""
    return service.admin_account(session, account_id)


@router.get("/admin/accounts/{account_id}/document")
def admin_account_document(account_id: uuid.UUID, principal: Principal = Depends(admin_only), session: Session = Depends(get_session)) -> FileResponse:
    """14."""
    return _file(service.admin_account_document(session, account_id))


def _action(name: str):  # noqa: ANN202
    def endpoint(
        account_id: uuid.UUID, body: Annotated[dict[str, Any] | None, Body()] = None,
        principal: Principal = Depends(admin_only), session: Session = Depends(get_session),
    ) -> dict[str, Any]:
        return {"account": service.admin_account_action(session, principal, account_id, name, body)}

    endpoint.__name__ = f"admin_{name}"
    return endpoint


for _name in ("approve", "reject", "suspend", "deactivate", "reactivate"):  # 15–19
    router.post(f"/admin/accounts/{{account_id}}/{_name}")(_action(_name))


@router.get("/admin/change-requests")
def admin_change_requests(
    status: ChangeRequestStatus | None = None, page: Page = 1,
    principal: Principal = Depends(admin_only), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """22."""
    return service.admin_change_requests(session, status, page)


@router.get("/admin/change-requests/{cr_id}")
def admin_change_request(cr_id: uuid.UUID, principal: Principal = Depends(admin_only), session: Session = Depends(get_session)) -> dict[str, Any]:
    """23."""
    return {"change_request": service.admin_change_request(session, cr_id)}


@router.get("/admin/change-requests/{cr_id}/document")
def admin_change_request_document(cr_id: uuid.UUID, principal: Principal = Depends(admin_only), session: Session = Depends(get_session)) -> FileResponse:
    """24."""
    return _file(service.admin_change_request_document(session, cr_id))


@router.post("/admin/change-requests/{cr_id}/approve")
def admin_approve_change_request(
    cr_id: uuid.UUID, principal: Principal = Depends(admin_only), session: Session = Depends(get_session)
) -> dict[str, Any]:
    """25."""
    return {"change_request": service.admin_decide_change_request(session, principal, cr_id, True, None)}


@router.post("/admin/change-requests/{cr_id}/reject")
def admin_reject_change_request(
    cr_id: uuid.UUID, body: Annotated[dict[str, Any] | None, Body()] = None,
    principal: Principal = Depends(admin_only), session: Session = Depends(get_session),
) -> dict[str, Any]:
    """26."""
    return {"change_request": service.admin_decide_change_request(session, principal, cr_id, False, body)}
