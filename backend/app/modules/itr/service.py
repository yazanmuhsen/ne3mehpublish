"""Module 2.10 endpoint logic (docs/contracts/itr.md)."""

from __future__ import annotations

import hashlib
import uuid
from datetime import date, timedelta
from decimal import Decimal
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.audit import write_admin_action
from app.core.auth.models import Account
from app.core.clock import utcnow
from app.core.db import lock_in_order, new_session, unit_of_work
from app.core.errors import AppError, ErrorCode, FieldError
from app.core.files import StoredFile, get_file_store
from app.core.permissions import Principal
from app.core.schemas import PAGE_SIZE
from app.modules.itr import compute, render
from app.modules.itr.models import PER_CATEGORY, FactorKind, GeneratedReport, ImpactFactor, ReportStatus

MAX_ATTEMPTS = 3  # SD §12.3
LEASE = timedelta(minutes=2)


# ============================================================================ figures


def my_impact(session: Session, principal: Principal, date_from: date | None, date_to: date | None) -> dict[str, Any]:
    f, t = compute.check_period(date_from, date_to)
    return {"impact": compute.organization(session, principal.id, f, t)}


def overview(session: Session, date_from: date | None, date_to: date | None) -> dict[str, Any]:
    f, t = compute.check_period(date_from, date_to)
    return {"overview": compute.platform(session, f, t)}


# ============================================================================ factors (FR-ITR-05, C5)


def factor_out(f: ImpactFactor) -> dict[str, Any]:
    return {"id": f.id, "kind": f.kind, "name": f.name, "value": str(f.value.normalize()), "unit": f.unit, "category": f.category,
            "source": f.source, "effective_date": f.effective_date, "created_at": f.created_at}


def list_factors(session: Session, kind: str | None) -> dict[str, Any]:
    q = select(ImpactFactor).order_by(ImpactFactor.kind, ImpactFactor.category.nulls_first(), ImpactFactor.effective_date.desc())
    if kind:
        q = q.where(ImpactFactor.kind == kind)
    return {"items": [factor_out(f) for f in session.execute(q).scalars()]}


def add_factor(session: Session, admin: Principal, kind: str, name: str | None, value: Decimal | None, unit: str | None,
               category: str | None, source: str | None, effective_date: date | None) -> dict[str, Any]:
    fields: list[FieldError] = []
    n, u, src = (name or "").strip(), (unit or "").strip(), (source or "").strip()
    if not 2 <= len(n) <= 100:
        fields.append(FieldError("name", "LENGTH_INVALID"))
    if value is None:
        fields.append(FieldError("value", "FIELD_REQUIRED"))
    elif not value.is_finite() or value <= 0 or value.as_tuple().exponent < -4 or value >= Decimal("100000000"):  # type: ignore[operator]
        fields.append(FieldError("value", "VALUE_OUT_OF_RANGE"))
    if not 1 <= len(u) <= 30:
        fields.append(FieldError("unit", "LENGTH_INVALID"))
    if not 1 <= len(src) <= 300:
        fields.append(FieldError("source", "LENGTH_INVALID"))
    if effective_date is None:
        fields.append(FieldError("effective_date", "FIELD_REQUIRED"))
    k = FactorKind(kind)
    if k in PER_CATEGORY and not category:
        fields.append(FieldError("category", "FIELD_REQUIRED"))
    elif k == FactorKind.KG_PER_MEAL and category:
        fields.append(FieldError("category", "VALUE_OUT_OF_RANGE"))
    elif k in (FactorKind.WASTE_AVOIDED_PER_KG, FactorKind.CO2_AVOIDED_PER_KG) and category not in compute.FOOD:
        fields.append(FieldError("category", "VALUE_OUT_OF_RANGE"))  # food kg × the category's factor
    if fields:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=fields)
    session.rollback()
    try:
        with unit_of_work(session) as uow:
            f = ImpactFactor(kind=k.value, name=n, value=value, unit=u, category=category or None, source=src,
                             effective_date=effective_date, created_by=admin.id)
            uow.session.add(f)
            uow.session.flush()
            write_admin_action(uow.session, admin_id=admin.id, action="IMPACT_FACTOR_ADDED", target_type="impact_factor", target_id=f.id,
                               details={"kind": f.kind, "category": f.category, "value": str(value), "effective_date": effective_date.isoformat()})
            uow.session.flush()
            return {"factor": factor_out(f)}
    except IntegrityError as e:  # impact_factor_version_uq
        raise AppError("ALREADY_EXISTS") from e


# ============================================================================ reports (FR-ITR-04, D-32, D-33)


def report_out(r: GeneratedReport) -> dict[str, Any]:
    return {"id": r.id, "scope": r.scope, "from": r.date_from, "to": r.date_to, "format": r.format, "status": r.status, "language": r.language,
            "figures": r.figures, "factors_used": r.factors_used,
            "file_url": f"/api/v1/impact-reports/{r.id}/file" if r.status == ReportStatus.READY else None, "created_at": r.created_at}


def create_report(session: Session, principal: Principal, crid: uuid.UUID, scope: str, date_from: date | None, date_to: date | None,
                  fmt: str) -> tuple[dict[str, Any], bool]:
    f, t = compute.check_period(date_from, date_to)
    if scope == "PLATFORM" and not principal.is_admin:
        raise AppError(ErrorCode.FORBIDDEN)
    if scope == "ORGANIZATION" and principal.is_admin:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError("scope", "VALUE_OUT_OF_RANGE")])
    session.rollback()
    with unit_of_work(session) as uow:
        s = uow.session
        again = s.execute(select(GeneratedReport).where(GeneratedReport.owner_id == principal.id,
                                                        GeneratedReport.client_request_id == crid)).scalar_one_or_none()
        if again is not None:
            return {"report": report_out(again)}, False
        lang = s.get(Account, principal.id).preferred_language or "EN"
        r = GeneratedReport(owner_id=principal.id, client_request_id=crid, scope=scope, date_from=f, date_to=t, format=fmt,
                            language=lang if lang in ("AR", "EN") else "EN", status=ReportStatus.PENDING.value)
        s.add(r)
        s.flush()
        return {"report": report_out(r)}, True


def _own_report(session: Session, principal: Principal, report_id: uuid.UUID) -> GeneratedReport:
    r = session.get(GeneratedReport, report_id)
    if r is None or r.owner_id != principal.id:
        raise AppError(ErrorCode.NOT_FOUND)
    return r


def list_reports(session: Session, principal: Principal, page: int) -> dict[str, Any]:
    base = select(GeneratedReport).where(GeneratedReport.owner_id == principal.id)
    total = session.execute(select(func.count()).select_from(base.subquery())).scalar_one()
    rows = session.execute(base.order_by(GeneratedReport.created_at.desc(), GeneratedReport.id.desc())
                           .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE)).scalars()
    return {"items": [report_out(r) for r in rows], "page": page, "page_size": PAGE_SIZE, "total": total}


def get_report(session: Session, principal: Principal, report_id: uuid.UUID) -> dict[str, Any]:
    return {"report": report_out(_own_report(session, principal, report_id))}


def report_file(session: Session, principal: Principal, report_id: uuid.UUID) -> tuple[bytes, str, str]:
    r = _own_report(session, principal, report_id)
    if r.status != ReportStatus.READY:
        raise AppError(ErrorCode.INVALID_STATUS, current_status=r.status)
    sf = session.get(StoredFile, r.file_id)
    with get_file_store().open(sf.storage_key) as fh:
        data = fh.read()
    name = f"ne3meh-impact-{r.date_from.isoformat()}-{r.date_to.isoformat()}.{r.format.lower()}"
    return data, "text/csv; charset=utf-8" if sf.content_type == "text/csv" else sf.content_type, name


# ---- the worker --------------------------------------------------------------------------------------------


def claim_report() -> uuid.UUID | None:
    now = utcnow()
    with unit_of_work() as uow:
        r = uow.session.execute(
            select(GeneratedReport).where(GeneratedReport.status == ReportStatus.PENDING.value,
                                          (GeneratedReport.lease_until.is_(None)) | (GeneratedReport.lease_until < now))
            .order_by(GeneratedReport.created_at).limit(1).with_for_update(skip_locked=True)
        ).scalar_one_or_none()
        if r is None:
            return None
        r.attempts += 1
        r.lease_until = now + LEASE
        return r.id


def generate(report_id: uuid.UUID) -> str:
    """Compute the figures once (the snapshot), render the file, store it, mark READY. Errors: retried, FAILED after 3."""
    try:
        with new_session() as s:
            r = s.get(GeneratedReport, report_id)
            figures = (compute.platform(s, r.date_from, r.date_to) if r.scope == "PLATFORM"
                       else compute.organization(s, r.owner_id, r.date_from, r.date_to))
            created = utcnow().date().isoformat()
            data = (render.render_pdf if r.format == "PDF" else render.render_csv)(figures, r.scope, r.language, created)
            content_type = "application/pdf" if r.format == "PDF" else "text/csv"
            owner = r.owner_id
        store = get_file_store()
        temp = store.new_temp_path()
        temp.write_bytes(data)
        key = f"impact_report/{uuid.uuid4().hex}"
        store.put(temp, key)
        with unit_of_work() as uow:
            uow.on_rollback(lambda: store.delete(key))
            row = lock_in_order(uow.session, [(GeneratedReport, report_id)])[(GeneratedReport, report_id)]
            if row.status != ReportStatus.PENDING:
                store.delete(key)
                return row.status
            sf = StoredFile(owner_account_id=owner, purpose="IMPACT_REPORT", content_type=content_type, size_bytes=len(data),
                            sha256=hashlib.sha256(data).hexdigest(), storage_key=key)
            uow.session.add(sf)
            uow.session.flush()
            row.figures, row.factors_used, row.file_id = figures, compute.factors_used(figures), sf.id
            row.status, row.finished_at, row.lease_until = ReportStatus.READY.value, utcnow(), None
            return ReportStatus.READY.value
    except Exception as e:  # noqa: BLE001
        with unit_of_work() as uow:
            row = lock_in_order(uow.session, [(GeneratedReport, report_id)])[(GeneratedReport, report_id)]
            row.last_error, row.lease_until = repr(e)[:500], None
            if row.attempts >= MAX_ATTEMPTS:
                row.status, row.finished_at = ReportStatus.FAILED.value, utcnow()
            return row.status
