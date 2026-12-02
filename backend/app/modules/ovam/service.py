"""Module 2.1 OVAM business rules (docs/specs/Ne3meh_Module_2.1_OVAM.md Part B §6 logic notes).

Every state change: lock in GR-06 order (account first), re-read the status (GR-03), change with a
conditional update, log it (GR-10), notify after commit (GR-07, via the 2.8 stubs).
"""

from __future__ import annotations

import secrets
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import ActorType, write_admin_action, write_status_log
from app.core.auth.models import (
    CATEGORY_TYPE,
    Account,
    AccountStatus,
    AccountStatusLog,
    AuthSession,
    Category,
    Language,
    Role,
    SessionEndReason,
    StatusEvent,
    needs_location,
    needs_registration,
)
from app.core.auth.passwords import hash_password, hash_token, needs_rehash, verify_password
from app.core.auth.service import open_session
from app.core.clock import utcnow
from app.core.db import UnitOfWork, conditional_update, lock_in_order, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError
from app.core.files import FileKind, ReceivedFile, ReceivedForm, StoredFile, store_file
from app.core.permissions import Principal
from app.core.settings import get_platform_settings
from app.modules import na
from app.modules.ovam import stubs
from app.modules.ovam import validation as v
from app.modules.ovam.models import ChangeRequestStatus, PasswordResetToken, ProfileChangeRequest
from app.modules.ovam.views import account_out, change_request_out, pending_change_request

RESTRICTED = {AccountStatus.SUSPENDED.value: "ACCOUNT_SUSPENDED", AccountStatus.DEACTIVATED.value: "ACCOUNT_DEACTIVATED"}
RESET_LINK = "ne3meh://reset?token={token}"  # A-OVAM-16: the link opens the app (Q-14)


# ============================================================================== helpers


def _lock_account(uow: UnitOfWork, account_id: uuid.UUID) -> Account:
    account = lock_in_order(uow.session, [(Account, account_id)])[(Account, account_id)]
    if account is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return account


def _org_target(uow: UnitOfWork, account_id: uuid.UUID) -> Account:
    """Admin endpoints: the target must be an organization account (PFR-OVAM-01.4, AC-OVAM-39)."""
    account = lock_in_order(uow.session, [(Account, account_id)])[(Account, account_id)]
    if account is None or account.role != Role.ORG.value:
        raise AppError(ErrorCode.NOT_FOUND)
    return account


def _category(raw: Any, errors: v.Errors, field: str = "category") -> Category | None:
    value = v.clean(raw)
    if value is None:
        errors.add(field, v.FIELD_REQUIRED)
        return None
    try:
        return Category(value)
    except ValueError:
        errors.add(field, v.CATEGORY_INVALID)
        return None


def _log(session: Session, account: Account, event: StatusEvent, from_status: str | None, to_status: str,
         actor_type: ActorType, actor_id: uuid.UUID | None, reason: str | None = None) -> AccountStatusLog:
    return write_status_log(session, AccountStatusLog, account_id=account.id, from_status=from_status, to_status=to_status,
                     event=event.value, reason=reason, actor_type=actor_type, actor_id=actor_id)


def _store(uow: UnitOfWork, received: ReceivedFile, purpose: str, owner: uuid.UUID | None) -> StoredFile:
    row = store_file(uow, received, purpose=purpose, owner_account_id=owner)
    uow.session.flush()
    return row


# ============================================================================== visitor


def register(session: Session, form: ReceivedForm) -> tuple[Account, str]:
    """Endpoint 1 (logic note 1). Creates a PENDING account and logs it in (BR-OVAM-05.7)."""
    try:
        f = form.fields
        errors = v.Errors()
        category = _category(f.get("category"), errors)
        name = v.clean(f.get("name"))
        errors.add("name", v.length(name, 2, 100))
        address = v.clean(f.get("address_text"))
        errors.add("address_text", v.length(address, 1, 200))
        contact = v.clean(f.get("contact_person_name"))
        errors.add("contact_person_name", v.length(contact, 2, 100))
        email = (v.clean(f.get("email")) or "").lower() or None
        errors.add("email", v.email_code(email))
        phone, code = v.phone_value(v.clean(f.get("phone")))
        errors.add("phone", code)
        password = f.get("password") or ""
        errors.add("password", v.password_code(password))
        lang = (v.clean(f.get("preferred_language")) or "").upper()
        errors.add("preferred_language", None if lang in (Language.AR, Language.EN) else (v.FIELD_REQUIRED if not lang else v.INVALID_FORMAT))
        registration = location = participants = None
        if category is not None:
            if needs_registration(category):
                registration = v.clean(f.get("registration_number"))
                errors.add("registration_number", v.length(registration, 3, 50))
                if form.file is None:
                    errors.add("document", v.DOCUMENT_REQUIRED)
            location, code = v.location_value(f.get("latitude"), f.get("longitude"), required=needs_location(category))
            errors.add("latitude", code)
            if category == Category.INDEPENDENT_VOLUNTEER:
                participants, code = v.participants_value(f.get("participant_count"))
                errors.add("participant_count", code)
        errors.raise_if_any()
        assert category is not None and email is not None and name is not None
        if session.execute(select(Account.id).where(Account.email == email)).first():
            raise AppError("EMAIL_TAKEN")  # AC-OVAM-01: any status, any letter case
        session.rollback()

        org_type, kind = CATEGORY_TYPE[category]
        try:
            with unit_of_work(session) as uow:
                document_id = None
                if needs_registration(category) and form.file is not None:
                    document_id = _store(uow, form.file, "REGISTRATION_DOCUMENT", None).id
                account = Account(
                    email=email, password_hash=hash_password(password), role=Role.ORG.value,  # role/status never from the client
                    status=AccountStatus.PENDING.value, category=category.value, org_type=org_type.value,
                    kind=kind.value if kind else None, name=name, registration_number=registration,
                    address_text=address, latitude=location[0] if location else None,
                    longitude=location[1] if location else None, contact_person_name=contact, phone=phone,
                    document_file_id=document_id, participant_count=participants, preferred_language=lang,
                )
                uow.session.add(account)
                uow.session.flush()
                if document_id is not None:
                    uow.session.get(StoredFile, document_id).owner_account_id = account.id
                _log(uow.session, account, StatusEvent.REGISTERED, None, AccountStatus.PENDING.value,
                     ActorType.ORGANIZATION, account.id)
                token = open_session(uow.session, account)
        except IntegrityError as exc:  # two registrations with one email at the same moment
            if "uq_account_email" in str(exc.orig):
                raise AppError("EMAIL_TAKEN") from None
            raise
        return account, token
    finally:
        form.discard()  # removes the temp file if it was not stored (store_file moves it on success)


def login(session: Session, email: str, password: str) -> tuple[Account, str]:
    """Endpoint 2 (logic note 2): lock check → password → status → reset the count → session."""
    email = email.strip().lower()
    found = session.execute(select(Account).where(Account.email == email)).scalar_one_or_none()
    if found is None:
        verify_password(None, password)  # same work, same answer (BR-OVAM-05.4)
        session.rollback()
        raise AppError(ErrorCode.INVALID_CREDENTIALS)
    settings = get_platform_settings(session)
    session.rollback()
    outcome: tuple[Any, ...]
    with unit_of_work(session) as uow:
        a = _lock_account(uow, found.id)
        now = utcnow()
        if a.locked_until is not None and a.locked_until > now:
            outcome = ("locked", a.locked_until)  # refused even with the correct password; not counted
        elif not verify_password(a.password_hash, password):
            a.failed_login_count += 1  # only a wrong password on an existing email counts
            if a.failed_login_count >= settings.login_lockout_failures:
                a.failed_login_count = 0
                a.locked_until = now + timedelta(minutes=settings.login_lockout_minutes)
                outcome = ("locked", a.locked_until)
            else:
                outcome = ("invalid",)
        elif a.status in RESTRICTED:
            outcome = ("restricted", RESTRICTED[a.status])  # only after the correct password
        else:
            a.failed_login_count = 0
            a.locked_until = None
            a.last_login_at = now
            if needs_rehash(a.password_hash):
                a.password_hash = hash_password(password)
            outcome = ("ok", open_session(uow.session, a), a)
    match outcome:
        case ("locked", until):
            raise AppError("ACCOUNT_LOCKED", locked_until=until.isoformat())
        case ("invalid",):
            raise AppError(ErrorCode.INVALID_CREDENTIALS)
        case ("restricted", code):
            raise AppError(code)
        case ("ok", token, account):
            return account, token
    raise AssertionError(outcome)


def request_password_reset(session: Session, email: str) -> None:
    """Endpoint 4: always the same answer; a newer request invalidates older links."""
    clean = (v.clean(email) or "").lower() or None
    errors = v.Errors()
    errors.add("email", v.email_code(clean))
    errors.raise_if_any()
    found = session.execute(select(Account).where(Account.email == clean)).scalar_one_or_none()
    settings = get_platform_settings(session)
    session.rollback()
    if found is None:
        return
    with unit_of_work(session) as uow:
        a = _lock_account(uow, found.id)
        now = utcnow()
        uow.session.execute(
            update(PasswordResetToken)
            .where(PasswordResetToken.account_id == a.id, PasswordResetToken.used_at.is_(None),
                   PasswordResetToken.invalidated_at.is_(None))
            .values(invalidated_at=now)
        )
        token = secrets.token_urlsafe(32)
        expires = now + timedelta(minutes=settings.password_reset_validity_minutes)
        reset = PasswordResetToken(account_id=a.id, token_hash=hash_token(token), expires_at=expires)
        uow.session.add(reset)
        uow.session.flush()
        # 2.8: email only (GR-15), in the account's language at send time; the link leaves the DB once sent.
        na.send_account_email(uow.session, a.id, na.EventCode.PASSWORD_RESET,
                              {"link": RESET_LINK.format(token=token), "expires_at": expires.isoformat()},
                              dedupe_extra=str(reset.id))


def confirm_password_reset(session: Session, token: str | None, new_password: str | None) -> None:
    """Endpoint 5: single-use, unexpired, not replaced; clears the lock; other sessions stay (A-OVAM-17)."""
    errors = v.Errors()
    errors.add("token", None if v.clean(token) else v.FIELD_REQUIRED)
    errors.add("new_password", v.password_code(new_password))
    errors.raise_if_any()
    row = session.execute(select(PasswordResetToken).where(PasswordResetToken.token_hash == hash_token(token.strip()))).scalar_one_or_none()
    session.rollback()
    if row is None:
        raise AppError("INVALID_OR_EXPIRED_TOKEN")
    with unit_of_work(session) as uow:
        locked = lock_in_order(uow.session, [(Account, row.account_id), (PasswordResetToken, row.id)])
        a, t = locked[(Account, row.account_id)], locked[(PasswordResetToken, row.id)]
        now = utcnow()
        if t.used_at is not None or t.invalidated_at is not None or t.expires_at <= now:
            raise AppError("INVALID_OR_EXPIRED_TOKEN")
        t.used_at = now
        a.password_hash = hash_password(new_password)
        a.failed_login_count = 0
        a.locked_until = None


# ============================================================================== own account

_ALWAYS_EDITABLE = {"description", "address_text", "latitude", "longitude", "phone", "contact_person_name"}


def _editable(principal: Principal) -> None:
    """Gate "Editable" (module §8): Approved or Rejected; Pending → NOT_EDITABLE_IN_STATUS."""
    if principal.status not in (AccountStatus.APPROVED.value, AccountStatus.REJECTED.value):
        raise AppError("NOT_EDITABLE_IN_STATUS")


def update_profile(session: Session, principal: Principal, body: dict[str, Any]) -> dict[str, Any]:
    """Endpoint 7 (logic note 6): the field table per status and category; partial; null clears."""
    _editable(principal)
    session.rollback()
    with unit_of_work(session) as uow:
        a = _lock_account(uow, principal.id)
        if a.status not in (AccountStatus.APPROVED.value, AccountStatus.REJECTED.value):  # GR-03 re-read
            raise AppError("NOT_EDITABLE_IN_STATUS")
        rejected = a.status == AccountStatus.REJECTED.value

        errors = v.Errors()
        target = Category(a.category)
        if "category" in body and rejected:
            target = _category(body["category"], errors) or target
        independent = target == Category.INDEPENDENT_VOLUNTEER

        not_editable: list[FieldError] = []
        use_request: list[FieldError] = []
        for key in body:
            if key in _ALWAYS_EDITABLE or (key == "category" and rejected):
                continue
            if key == "participant_count" and independent:
                continue
            if key == "name" and (rejected or independent):
                continue
            if key == "registration_number" and not independent:
                if rejected:
                    continue
                use_request.append(FieldError(key, "USE_CHANGE_REQUEST"))
                continue
            if key == "name":
                use_request.append(FieldError(key, "USE_CHANGE_REQUEST"))
                continue
            not_editable.append(FieldError(key, "FIELD_NOT_EDITABLE"))
        if not_editable:
            raise AppError("FIELD_NOT_EDITABLE", fields=not_editable)
        if use_request:
            raise AppError("USE_CHANGE_REQUEST", fields=use_request)

        changes: dict[str, Any] = {}
        if "name" in body:
            name = v.clean(body["name"])
            errors.add("name", v.length(name, 2, 100))
            changes["name"] = name
        if "description" in body:
            desc = v.clean(body["description"])
            errors.add("description", v.length(desc, 0, 500, required=False))
            changes["description"] = desc
        if "address_text" in body:
            addr = v.clean(body["address_text"])
            errors.add("address_text", v.length(addr, 1, 200))
            changes["address_text"] = addr
        if "contact_person_name" in body:
            contact = v.clean(body["contact_person_name"])
            errors.add("contact_person_name", v.length(contact, 2, 100))
            changes["contact_person_name"] = contact
        if "phone" in body:
            phone, code = v.phone_value(v.clean(body["phone"]))
            errors.add("phone", code)
            changes["phone"] = phone
        if "registration_number" in body:
            reg = v.clean(body["registration_number"])
            errors.add("registration_number", v.length(reg, 3, 50))
            changes["registration_number"] = reg
        if "participant_count" in body:
            n, code = v.participants_value(body["participant_count"])
            errors.add("participant_count", code)
            changes["participant_count"] = n
        if "latitude" in body or "longitude" in body:
            lat = body.get("latitude", a.latitude)
            lng = body.get("longitude", a.longitude)
            loc, code = v.location_value(lat, lng, required=needs_location(target) and not rejected)
            errors.add("latitude", code)
            changes["latitude"], changes["longitude"] = (loc if loc else (None, None))
        errors.raise_if_any()

        if target.value != a.category:  # Rejected only: re-derive type/kind; clear what the category does not use
            org_type, kind = CATEGORY_TYPE[target]
            changes.update(category=target.value, org_type=org_type.value, kind=kind.value if kind else None)
            if target == Category.INDEPENDENT_VOLUNTEER:
                changes.update(registration_number=None, document_file_id=None)
            else:
                changes["participant_count"] = None

        changed = {k: val for k, val in changes.items() if getattr(a, k) != val}
        if changed:  # GR-08: a no-op edit changes nothing
            for k, val in changed.items():
                setattr(a, k, val)
            a.version += 1
        uow.session.flush()
        return account_out(uow.session, a)


def replace_logo(session: Session, principal: Principal, received: ReceivedFile) -> str:
    """Endpoint 8: the new logo becomes visible only once stored and committed (GR-12)."""
    session.rollback()
    with unit_of_work(session) as uow:
        a = _lock_account(uow, principal.id)
        if a.status not in (AccountStatus.APPROVED.value, AccountStatus.REJECTED.value):
            received.discard()
            raise AppError("NOT_EDITABLE_IN_STATUS")
        a.logo_file_id = _store(uow, received, "LOGO", a.id).id
        a.version += 1
    return f"/api/v1/organizations/{a.id}/logo"


def replace_document(session: Session, principal: Principal, received: ReceivedFile) -> None:
    """Endpoint 9: Rejected only (A-OVAM-13); others → NOT_EDITABLE_IN_STATUS (AC-OVAM-40)."""
    session.rollback()
    with unit_of_work(session) as uow:
        a = _lock_account(uow, principal.id)
        if a.status != AccountStatus.REJECTED.value:
            received.discard()
            raise AppError("NOT_EDITABLE_IN_STATUS")
        if not needs_registration(a.category):
            received.discard()
            raise AppError("FIELD_NOT_EDITABLE", fields=[FieldError("file", "FIELD_NOT_EDITABLE")])
        a.document_file_id = _store(uow, received, "REGISTRATION_DOCUMENT", a.id).id
        a.version += 1


def resubmit(session: Session, principal: Principal) -> dict[str, Any]:
    """Endpoint 10 (logic note 9): completeness for the current category, then REJECTED → PENDING."""
    session.rollback()
    with unit_of_work(session) as uow:
        a = _lock_account(uow, principal.id)
        if a.status != AccountStatus.REJECTED.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=a.status)
        errors = v.Errors()
        for field, value in (("address_text", a.address_text), ("contact_person_name", a.contact_person_name), ("phone", a.phone)):
            errors.add(field, None if value else v.FIELD_REQUIRED)
        if needs_registration(a.category):
            errors.add("registration_number", None if a.registration_number else v.FIELD_REQUIRED)
            errors.add("document", None if a.document_file_id else v.DOCUMENT_REQUIRED)
        if needs_location(a.category):
            errors.add("latitude", None if a.latitude is not None else v.LOCATION_REQUIRED)
        if a.category == Category.INDEPENDENT_VOLUNTEER:
            errors.add("participant_count", None if a.participant_count else v.FIELD_REQUIRED)
        errors.raise_if_any()
        if not conditional_update(uow.session, Account, Account.id == a.id, Account.status == AccountStatus.REJECTED.value,
                                  status=AccountStatus.PENDING.value, version=Account.version + 1):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=a.status)
        uow.session.refresh(a)
        _log(uow.session, a, StatusEvent.RESUBMITTED, AccountStatus.REJECTED.value, AccountStatus.PENDING.value,
             ActorType.ORGANIZATION, a.id)
        return account_out(uow.session, a)


def submit_change_request(session: Session, principal: Principal, form: ReceivedForm) -> dict[str, Any]:
    """Endpoint 20 (logic note 7, BR-OVAM-12)."""
    try:
        f = form.fields
        session.rollback()
        with unit_of_work(session) as uow:
            a = _lock_account(uow, principal.id)
            if a.status != AccountStatus.APPROVED.value:  # GR-03 re-read
                raise AppError(ErrorCode.ACCOUNT_NOT_APPROVED)
            if pending_change_request(uow.session, a.id) is not None:
                raise AppError("CHANGE_REQUEST_PENDING")
            name = v.clean(f.get("requested_name"))
            number = v.clean(f.get("requested_registration_number"))
            errors = v.Errors()
            errors.add("requested_name", v.length(name, 2, 100, required=False))
            errors.add("requested_registration_number", v.length(number, 3, 50, required=False))
            errors.raise_if_any()
            changes_name = name is not None and name != a.name
            changes_number = number is not None and number != a.registration_number
            if not changes_name and not changes_number:
                errors.add("requested_name", v.CHANGE_NOTHING_CHANGED)
            if changes_number and form.file is None:
                errors.add("document", v.DOCUMENT_REQUIRED)
            errors.raise_if_any()
            document_id = _store(uow, form.file, "CHANGE_REQUEST_DOCUMENT", a.id).id if form.file else None
            cr = ProfileChangeRequest(
                account_id=a.id, current_name=a.name, current_registration_number=a.registration_number,
                requested_name=name if changes_name else None, requested_registration_number=number if changes_number else None,
                document_file_id=document_id, status=ChangeRequestStatus.PENDING.value,
            )
            uow.session.add(cr)
            try:
                uow.session.flush()
            except IntegrityError:
                raise AppError("CHANGE_REQUEST_PENDING") from None
            return change_request_out(cr, a)
    finally:
        form.discard()


def cancel_change_request(session: Session, principal: Principal) -> None:
    """Endpoint 21: PENDING → CANCELLED by the organization. If an administrator decided first, 409."""
    session.rollback()
    with unit_of_work(session) as uow:
        a = _lock_account(uow, principal.id)
        if a.status != AccountStatus.APPROVED.value:
            raise AppError(ErrorCode.ACCOUNT_NOT_APPROVED)
        cr = pending_change_request(uow.session, a.id)
        if cr is None:
            latest = uow.session.execute(
                select(ProfileChangeRequest).where(ProfileChangeRequest.account_id == a.id)
                .order_by(ProfileChangeRequest.created_at.desc()).limit(1)
            ).scalar_one_or_none()
            if latest is not None and latest.decided_by_type == ActorType.ADMIN.value:
                raise AppError(ErrorCode.INVALID_STATUS, current_status=latest.status)  # AC-OVAM-36
            raise AppError(ErrorCode.NOT_FOUND)
        if not conditional_update(
            uow.session, ProfileChangeRequest, ProfileChangeRequest.id == cr.id,
            ProfileChangeRequest.status == ChangeRequestStatus.PENDING.value,
            status=ChangeRequestStatus.CANCELLED.value, decided_at=utcnow(),
            decided_by_type=ActorType.ORGANIZATION.value, decided_by_id=a.id,
        ):
            uow.session.refresh(cr)
            raise AppError(ErrorCode.INVALID_STATUS, current_status=cr.status)


def account_is_active(account: Account | None) -> bool:
    """Exposed (brief §9, SR-08): an organization others may see, browse or be matched with."""
    return account is not None and account.role == Role.ORG.value and account.status == AccountStatus.APPROVED.value


def active_account_clause() -> Any:
    """The same rule as a SQL condition on Account, for list and matching queries (2.2, 2.4, 2.5, 2.16)."""
    return (Account.role == Role.ORG.value) & (Account.status == AccountStatus.APPROVED.value)


def public_profile(session: Session, account_id: uuid.UUID) -> dict[str, Any]:
    """Endpoint 11 (BR-OVAM-06): an Approved organization's public fields only."""
    a = session.get(Account, account_id)
    if not account_is_active(a):
        raise AppError(ErrorCode.NOT_FOUND)
    return {
        "id": a.id, "name": a.name, "org_type": a.org_type, "kind": a.kind, "description": a.description,
        "logo_url": f"/api/v1/organizations/{a.id}/logo" if a.logo_file_id else None,
        "tags": stubs.tags_for(a), "rating": stubs.rating_summary(session, a.id),
    }


def logo_file(session: Session, principal: Principal, account_id: uuid.UUID) -> StoredFile:
    """The owner, an administrator, or an Approved account viewing an Approved organization."""
    a = session.get(Account, account_id)
    if a is None or a.role != Role.ORG.value or a.logo_file_id is None:
        raise AppError(ErrorCode.NOT_FOUND)
    allowed = (
        principal.is_admin
        or principal.id == a.id
        or (principal.status == AccountStatus.APPROVED.value and a.status == AccountStatus.APPROVED.value)
    )
    if not allowed:
        raise AppError(ErrorCode.NOT_FOUND)
    return session.get(StoredFile, a.logo_file_id)


# ============================================================================== administrator


def admin_accounts(session: Session, status: AccountStatus | None, page: int, q: str | None = None, org_type: str | None = None,
                   category: str | None = None) -> dict[str, Any]:
    """Endpoint 12: PENDING oldest first; others newest first; administrators never listed."""
    submitted = (
        select(AccountStatusLog.account_id, func.max(AccountStatusLog.created_at).label("submitted_at"))
        .where(AccountStatusLog.event.in_([StatusEvent.REGISTERED.value, StatusEvent.RESUBMITTED.value]))
        .group_by(AccountStatusLog.account_id)
        .subquery()
    )
    base = select(Account, func.coalesce(submitted.c.submitted_at, Account.created_at).label("submitted_at")).outerjoin(
        submitted, submitted.c.account_id == Account.id
    ).where(Account.role == Role.ORG.value)
    if status is not None:
        base = base.where(Account.status == status.value)
    if q and q.strip():  # 2.11 FR-AM-01: name contains, case-insensitive (Arabic or English)
        base = base.where(Account.name.ilike(f"%{q.strip()}%"))
    if org_type:
        base = base.where(Account.org_type == org_type)
    if category:
        base = base.where(Account.category == category)
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    order = base.selected_columns.submitted_at
    rows = session.execute(
        base.order_by(order.asc() if status == AccountStatus.PENDING else order.desc(), Account.id).offset((page - 1) * 20).limit(20)
    ).all()
    return {
        "items": [
            {"id": a.id, "name": a.name, "category": a.category, "org_type": a.org_type, "status": a.status, "submitted_at": at}
            for a, at in rows
        ],
        "page": page, "page_size": 20, "total": total,
    }


def admin_account(session: Session, account_id: uuid.UUID) -> dict[str, Any]:
    """Endpoint 13: all data, status history (newest first) with actor names."""
    a = session.get(Account, account_id)
    if a is None or a.role != Role.ORG.value:
        raise AppError(ErrorCode.NOT_FOUND)
    logs = session.execute(
        select(AccountStatusLog).where(AccountStatusLog.account_id == a.id).order_by(AccountStatusLog.created_at.desc(), AccountStatusLog.id)
    ).scalars().all()
    names = {}
    admin_ids = {log.actor_id for log in logs if log.actor_type == ActorType.ADMIN.value}
    if admin_ids:
        names = dict(session.execute(select(Account.id, Account.name).where(Account.id.in_(admin_ids))).all())
    history = [
        {
            "event": log.event, "from_status": log.from_status, "to_status": log.to_status, "actor_type": log.actor_type,
            "actor_name": "System" if log.actor_type == ActorType.SYSTEM.value
            else (a.name if log.actor_type == ActorType.ORGANIZATION.value else names.get(log.actor_id, "")),
            "reason": log.reason, "at": log.created_at,
        }
        for log in logs
    ]
    from app.modules.oqst.service import tags_for  # 2.15: active_tags (openapi AdminAccountDetail)

    return {"account": account_out(session, a), "status_history": history, "document_available": a.document_file_id is not None,
            "active_tags": tags_for(session, a)}


def admin_account_document(session: Session, account_id: uuid.UUID) -> StoredFile:
    a = session.get(Account, account_id)
    if a is None or a.role != Role.ORG.value or a.document_file_id is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return session.get(StoredFile, a.document_file_id)


# action → (allowed from, to, event, reason required, admin action name)
_ACTIONS: dict[str, tuple[set[str], str, StatusEvent, bool | None]] = {
    "approve": ({AccountStatus.PENDING.value}, AccountStatus.APPROVED.value, StatusEvent.APPROVED, None),
    "reject": ({AccountStatus.PENDING.value}, AccountStatus.REJECTED.value, StatusEvent.REJECTED, True),
    "suspend": ({AccountStatus.APPROVED.value}, AccountStatus.SUSPENDED.value, StatusEvent.SUSPENDED, True),
    "deactivate": ({AccountStatus.APPROVED.value, AccountStatus.SUSPENDED.value}, AccountStatus.DEACTIVATED.value,
                   StatusEvent.DEACTIVATED, True),
    "reactivate": ({AccountStatus.SUSPENDED.value}, AccountStatus.APPROVED.value, StatusEvent.REACTIVATED, False),
}

# BR-OVAM-07: email for every account event; in-app + push for approve, reject, reactivate.
_IN_APP = {StatusEvent.APPROVED, StatusEvent.REJECTED, StatusEvent.REACTIVATED}


def admin_account_action(session: Session, admin: Principal, account_id: uuid.UUID, action: str, body: dict[str, Any] | None) -> dict[str, Any]:
    """Endpoints 15–19 (logic notes 4 and 5). Suspend/deactivate is ONE transaction (AC-OVAM-37)."""
    allowed, to_status, event, reason_rule = _ACTIONS[action]
    reason = None if reason_rule is None else v.reason_value((body or {}).get("reason"), required=bool(reason_rule))
    session.rollback()
    with unit_of_work(session) as uow:
        a = _org_target(uow, account_id)
        from_status = a.status
        if from_status not in allowed or not conditional_update(
            uow.session, Account, Account.id == a.id, Account.status == from_status, status=to_status, version=Account.version + 1
        ):
            raise AppError(ErrorCode.INVALID_STATUS, current_status=from_status)
        uow.session.refresh(a)
        log = _log(uow.session, a, event, from_status, to_status, ActorType.ADMIN, admin.id, reason)
        uow.session.flush()
        write_admin_action(uow.session, admin_id=admin.id, action=f"ACCOUNT_{event.value}", target_type="account",
                           target_id=a.id, reason=reason, details={"from": from_status, "to": to_status})
        recipients: list[stubs.Recipient] = []
        if to_status in (AccountStatus.SUSPENDED.value, AccountStatus.DEACTIVATED.value):
            recipients = stubs.cancel_pending_proposals(uow.session, a.id)  # P1, same transaction
            cr = pending_change_request(uow.session, a.id)
            if cr is not None:  # BR-OVAM-12.5: cancelled by the system
                lock_in_order(uow.session, [(ProfileChangeRequest, cr.id)])
                cr.status = ChangeRequestStatus.CANCELLED.value
                cr.decided_at = utcnow()
                cr.decided_by_type = ActorType.SYSTEM.value
                cr.decided_by_id = None
            end_reason = SessionEndReason.ACCOUNT_SUSPENDED if to_status == AccountStatus.SUSPENDED.value else SessionEndReason.ACCOUNT_DEACTIVATED
            uow.session.execute(
                update(AuthSession).where(AuthSession.account_id == a.id, AuthSession.ended_at.is_(None))
                .values(ended_at=utcnow(), end_reason=end_reason.value)
            )
            na.remove_account_devices(uow.session, a.id)  # nothing may be pushed to it any more (FR-NA-02)
        if event == StatusEvent.REACTIVATED:
            stubs.request_matching_for_account(uow.session, a.id)  # TR8 (P8)
        # BR-OVAM-07 through 2.8 (outbox rows in this transaction; delivery after commit, GR-07).
        code = na.EventCode(f"ACCOUNT_{event.value}")
        params = {"reason": reason} if reason else {}
        na.send_account_email(uow.session, a.id, code, params, dedupe_extra=str(log.id))
        if event in _IN_APP:
            na.notify(uow.session, [a.id], code, params, ("ACCOUNT", a.id), dedupe_extra=str(log.id))
        for r in recipients:  # P1's counterparties (2.5)
            match_id = r.payload.get("match_id")
            target = ("MATCH", uuid.UUID(str(match_id))) if match_id else None
            na.notify(uow.session, [r.account_id], r.event, r.payload, target, dedupe_extra=None if target else str(log.id))
        uow.session.flush()
        return account_out(uow.session, a)


def admin_change_requests(session: Session, status: ChangeRequestStatus | None, page: int) -> dict[str, Any]:
    """Endpoint 22: PENDING oldest first; others newest first."""
    base = select(ProfileChangeRequest, Account).join(Account, Account.id == ProfileChangeRequest.account_id)
    if status is not None:
        base = base.where(ProfileChangeRequest.status == status.value)
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    order = ProfileChangeRequest.created_at.asc() if status == ChangeRequestStatus.PENDING else ProfileChangeRequest.created_at.desc()
    rows = session.execute(base.order_by(order, ProfileChangeRequest.id).offset((page - 1) * 20).limit(20)).all()
    return {
        "items": [
            {"id": cr.id, "account_id": cr.account_id, "account_name": a.name, "status": cr.status,
             "requested_name": cr.requested_name, "requested_registration_number": cr.requested_registration_number,
             "created_at": cr.created_at}
            for cr, a in rows
        ],
        "page": page, "page_size": 20, "total": total,
    }


def admin_change_request(session: Session, cr_id: uuid.UUID) -> dict[str, Any]:
    cr = session.get(ProfileChangeRequest, cr_id)
    if cr is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return change_request_out(cr, session.get(Account, cr.account_id))


def admin_change_request_document(session: Session, cr_id: uuid.UUID) -> StoredFile:
    cr = session.get(ProfileChangeRequest, cr_id)
    if cr is None or cr.document_file_id is None:
        raise AppError(ErrorCode.NOT_FOUND)
    return session.get(StoredFile, cr.document_file_id)


def admin_decide_change_request(session: Session, admin: Principal, cr_id: uuid.UUID, approve: bool,
                                body: dict[str, Any] | None) -> dict[str, Any]:
    """Endpoints 25–26 (logic note 8). Approve copies the values; the old document is kept (GR-11, C1)."""
    reason = None if approve else v.reason_value((body or {}).get("reason"), required=True)
    found = session.get(ProfileChangeRequest, cr_id)
    if found is None:
        raise AppError(ErrorCode.NOT_FOUND)
    account_id = found.account_id
    session.rollback()
    with unit_of_work(session) as uow:
        locked = lock_in_order(uow.session, [(Account, account_id), (ProfileChangeRequest, cr_id)])
        a, cr = locked[(Account, account_id)], locked[(ProfileChangeRequest, cr_id)]
        if cr.status != ChangeRequestStatus.PENDING.value:
            raise AppError(ErrorCode.INVALID_STATUS, current_status=cr.status)
        cr.current_name, cr.current_registration_number = a.name, a.registration_number  # snapshot at decision
        cr.status = (ChangeRequestStatus.APPROVED if approve else ChangeRequestStatus.REJECTED).value
        cr.decided_at = utcnow()
        cr.decided_by_type = ActorType.ADMIN.value
        cr.decided_by_id = admin.id
        cr.reason = reason
        if approve:
            if cr.requested_name is not None:
                a.name = cr.requested_name
            if cr.requested_registration_number is not None:
                a.registration_number = cr.requested_registration_number
            if cr.document_file_id is not None:
                a.document_file_id = cr.document_file_id
            a.version += 1
        event = "CHANGE_REQUEST_APPROVED" if approve else "CHANGE_REQUEST_REJECTED"
        write_admin_action(uow.session, admin_id=admin.id, action=event, target_type="profile_change_request",
                           target_id=cr.id, reason=reason, details={"account_id": str(a.id)})
        requested = {k: v for k, v in (("name", cr.requested_name), ("registration_number", cr.requested_registration_number))
                     if v is not None}
        if approve:  # FR-NA-04.1: previous and new values of the changed fields
            previous = {"name": cr.current_name, "registration_number": cr.current_registration_number}
            params: dict[str, Any] = {"previous": {k: previous[k] for k in requested}, "new": requested}
        else:
            params = {"reason": reason, "requested": requested}
        na.notify(uow.session, [a.id], na.EventCode(event), params, ("PROFILE_CHANGE_REQUEST", cr.id))
        uow.session.flush()
        return change_request_out(cr, a)
