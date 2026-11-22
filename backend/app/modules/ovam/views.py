"""Response shapes of docs/contracts/ovam.md (Account object, change request, list items)."""

from __future__ import annotations

from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus, AccountStatusLog, StatusEvent
from app.modules.ovam.models import ChangeRequestStatus, ProfileChangeRequest

API = "/api/v1"


def logo_url(account: Account) -> str | None:
    return f"{API}/organizations/{account.id}/logo" if account.logo_file_id else None


def pending_change_request(session: Session, account_id: Any) -> ProfileChangeRequest | None:
    return session.execute(
        select(ProfileChangeRequest).where(
            ProfileChangeRequest.account_id == account_id, ProfileChangeRequest.status == ChangeRequestStatus.PENDING.value
        )
    ).scalar_one_or_none()


def account_out(session: Session, a: Account) -> dict[str, Any]:
    """The Account object. Administrators return identity fields only (the org fields are null)."""
    last_decision = None
    if a.status == AccountStatus.REJECTED.value:
        log = session.execute(
            select(AccountStatusLog)
            .where(AccountStatusLog.account_id == a.id, AccountStatusLog.event == StatusEvent.REJECTED.value)
            .order_by(AccountStatusLog.created_at.desc())
            .limit(1)
        ).scalar_one_or_none()
        if log is not None:
            last_decision = {"event": log.event, "reason": log.reason, "at": log.created_at}
    cr = None if a.is_admin else pending_change_request(session, a.id)
    return {
        "id": a.id,
        "role": a.role,
        "email": a.email,
        "category": a.category,
        "org_type": a.org_type,
        "kind": a.kind,
        "status": a.status,
        "name": a.name,
        "registration_number": a.registration_number,
        "description": a.description,
        "address_text": a.address_text,
        "latitude": a.latitude,
        "longitude": a.longitude,
        "contact_person_name": a.contact_person_name,
        "phone": a.phone,
        "logo_url": logo_url(a),
        "has_document": a.document_file_id is not None,
        "participant_count": a.participant_count,
        "preferred_language": a.preferred_language,
        "last_decision": last_decision,
        "pending_change_request": None
        if cr is None
        else {
            "id": cr.id,
            "requested_name": cr.requested_name,
            "requested_registration_number": cr.requested_registration_number,
            "created_at": cr.created_at,
        },
        "created_at": a.created_at,
    }


def change_request_out(cr: ProfileChangeRequest, account: Account) -> dict[str, Any]:
    """A pending request shows the account's values in force now; a decided one keeps its snapshot."""
    pending = cr.status == ChangeRequestStatus.PENDING.value
    return {
        "id": cr.id,
        "status": cr.status,
        "account_id": cr.account_id,
        "account_name": account.name,
        "current_name": account.name if pending else cr.current_name,
        "requested_name": cr.requested_name,
        "current_registration_number": account.registration_number if pending else cr.current_registration_number,
        "requested_registration_number": cr.requested_registration_number,
        "document_available": cr.document_file_id is not None,
        "created_at": cr.created_at,
        "decided_at": cr.decided_at,
        "decided_by_type": cr.decided_by_type,
        "reason": cr.reason,
    }


def session_out(token: str, idle_minutes: int) -> dict[str, Any]:
    return {"token": token, "idle_timeout_seconds": idle_minutes * 60}
