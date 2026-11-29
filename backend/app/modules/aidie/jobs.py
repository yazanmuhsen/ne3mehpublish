"""Module 2.3 background work (SD §7.2, §11.4, ED-21).

**Extraction worker** (an outbox poller, every worker loop, poll ≤ 1 s):
1. claim one PROCESSING extraction whose lease is free (SKIP LOCKED) and remember its attempt;
2. mask the description and call the AI outside any transaction (time limit 15 s);
3. in one transaction: lock the row; write only if it is still PROCESSING with the same attempt
   (a late answer to an older attempt is ignored); validate (BR-AIDIE-06); create every Draft and its
   hints in a savepoint — any failure → none (FAILED SAVE_FAILED, AC-AIDIE-18); notify the donor.
   A provider error → FAILED with its code. Nothing reaches the app as an HTTP error.

**Stuck check** (every minute): PROCESSING for longer than 2 min → FAILED INTERRUPTED. A worker that
died mid-call loses its lease; another worker may re-claim the same attempt until then (C5).
"""

from __future__ import annotations

import logging
import uuid
from concurrent.futures import ThreadPoolExecutor
from concurrent.futures import TimeoutError as FutureTimeout
from dataclasses import dataclass
from datetime import timedelta

from apscheduler.triggers.cron import CronTrigger
from sqlalchemy import select

from app.core.ai import get_ai
from app.core.ai.interface import AiError, AiFailure, ExtractRequest, ExtractResult
from app.core.clock import AMMAN, utcnow
from app.core.config import get_config
from app.core.db import conditional_update, lock_in_order, new_session, unit_of_work
from app.core.jobs.pollers import outbox_poller
from app.core.jobs.scheduler import periodic
from app.modules import na
from app.modules.aidie import masking, validation
from app.modules.aidie.models import AiExtraction, DraftFieldHint, DraftItem, ExtractionStatus, FailureCode
from app.modules.dcm import transitions as T
from app.modules.dcm.models import Category, Unit
from app.modules.dcm.rules import OfferData

log = logging.getLogger("ne3meh.aidie.jobs")

INSTRUCTION = (
    "Extract the donation items from the description. Return each item once, in order of appearance, with "
    "item_name, quantity, unit, category, expiry_date, notes and ambiguous_fields. Use only the given unit and "
    "category codes. expiry_date only as a complete calendar date YYYY-MM-DD stated in the text; never convert "
    "relative dates. Leave a value null when it is not stated, and list a field in ambiguous_fields when the text "
    "is unclear about it. Never invent values. Keep item names and notes in the language they were written in. "
    "Do not return availability dates, locations, collection times or handling answers."
)


@dataclass(frozen=True)
class Claim:
    extraction_id: uuid.UUID
    attempt: int
    owner_id: uuid.UUID
    text: str


def build_request(description: str) -> ExtractRequest:
    """FR-AIDIE-01 / NFR-PRIV-04: only the fixed instruction, the codes and the masked text."""
    return ExtractRequest(instruction=INSTRUCTION, masked_text=masking.mask(description), category_codes=tuple(c.value for c in Category),
                          unit_codes=tuple(u.value for u in Unit))


def claim_next() -> Claim | None:
    cfg = get_config()
    now = utcnow()
    with unit_of_work() as uow:
        e = uow.session.execute(
            select(AiExtraction).where(
                AiExtraction.status == ExtractionStatus.PROCESSING.value,
                (AiExtraction.worker_lease_until.is_(None)) | (AiExtraction.worker_lease_until < now),
                AiExtraction.processing_started_at >= now - timedelta(seconds=cfg.extraction_stuck_seconds),
            ).order_by(AiExtraction.processing_started_at).limit(1).with_for_update(skip_locked=True)
        ).scalar_one_or_none()
        if e is None:
            return None
        e.worker_lease_until = now + timedelta(seconds=cfg.extraction_lease_seconds)
        return Claim(e.id, e.attempts, e.owner_id, e.description_text)


_pool = ThreadPoolExecutor(max_workers=2, thread_name_prefix="ai-extract")


def call_ai(request: ExtractRequest) -> ExtractResult:
    """The provider call with the ED-21 time limit; every failure becomes an AiError."""
    future = _pool.submit(get_ai().extract, request)
    try:
        return future.result(timeout=get_config().ai_extract_timeout_seconds)
    except FutureTimeout as exc:
        raise AiError(AiFailure.AI_TIMEOUT, "time limit") from exc
    except AiError:
        raise
    except Exception as exc:  # noqa: BLE001 — anything unexpected from a provider is "unavailable"
        raise AiError(AiFailure.AI_UNAVAILABLE, type(exc).__name__) from exc


def _current(session, claim: Claim) -> AiExtraction | None:  # noqa: ANN001
    e = lock_in_order(session, [(AiExtraction, claim.extraction_id)])[(AiExtraction, claim.extraction_id)]
    if e is None or e.status != ExtractionStatus.PROCESSING or e.attempts != claim.attempt:
        return None  # discarded, already finished, or a newer attempt: this answer is late → ignored
    return e


def _fail(claim: Claim, code: FailureCode) -> bool:
    with unit_of_work() as uow:
        e = _current(uow.session, claim)
        if e is None:
            return False
        e.status, e.failure_code, e.worker_lease_until, e.updated_at = ExtractionStatus.FAILED.value, code.value, None, utcnow()
        na.notify(uow.session, [e.owner_id], na.EventCode.EXTRACTION_FAILED, {"failure_code": code.value}, ("EXTRACTION", e.id))
        return True


def create_drafts(session, e: AiExtraction, items: tuple[validation.ValidItem, ...]) -> None:  # noqa: ANN001
    """FR-AIDIE-02: one Draft per item, in order, with its hints (createDrafts). Format-level data only."""
    for position, item in enumerate(items, start=1):
        data = OfferData(item_name=item.item_name, category=item.category, quantity=item.quantity, unit=item.unit,
                         expiry_date=item.expiry_date, notes=item.notes)
        offer = T.create_draft(session, e.owner_id, data, e.id)  # T2
        session.add(DraftItem(offer_id=offer.id, extraction_id=e.id, position=position))
        for field, hint in item.hints.items():
            session.add(DraftFieldHint(offer_id=offer.id, field=field, hint=hint.value))
        session.flush()


def record_result(claim: Claim, result: ExtractResult) -> bool:
    """Writes the answer if it is still wanted. False when it was late (ignored)."""
    valid = validation.validate_items(result)
    with unit_of_work() as uow:
        e = _current(uow.session, claim)
        if e is None:
            return False
        now = utcnow()
        if not valid.items:
            e.status, e.worker_lease_until, e.updated_at = ExtractionStatus.NO_ITEMS.value, None, now
            na.notify(uow.session, [e.owner_id], na.EventCode.EXTRACTION_NO_ITEMS, {}, ("EXTRACTION", e.id))
            return True
        try:
            with uow.session.begin_nested():  # all Drafts and hints, or none (AC-AIDIE-18)
                create_drafts(uow.session, e, valid.items)
        except Exception:  # noqa: BLE001
            log.exception("saving Drafts failed for extraction %s", e.id)
            e.status, e.failure_code = ExtractionStatus.FAILED.value, FailureCode.SAVE_FAILED.value
            e.worker_lease_until, e.updated_at = None, now
            na.notify(uow.session, [e.owner_id], na.EventCode.EXTRACTION_FAILED, {"failure_code": FailureCode.SAVE_FAILED.value},
                      ("EXTRACTION", e.id))
            return True
        e.status, e.more_items_found, e.worker_lease_until, e.updated_at = ExtractionStatus.COMPLETED.value, valid.more_items_found, None, now
        na.notify(uow.session, [e.owner_id], na.EventCode.DRAFTS_READY, {"count": len(valid.items)}, ("EXTRACTION", e.id))
        return True


def process(claim: Claim) -> None:
    try:
        result = call_ai(build_request(claim.text))
    except AiError as err:
        _fail(claim, FailureCode(err.code.value))
        return
    record_result(claim, result)


@outbox_poller("aidie_extraction")
def extraction_poller() -> int:
    """One extraction per call; the worker loop calls again while there is work."""
    claim = claim_next()
    if claim is None:
        return 0
    process(claim)
    return 1


def fail_stuck() -> int:
    """PROCESSING longer than the stuck limit → FAILED INTERRUPTED (one conditional update each)."""
    limit = utcnow() - timedelta(seconds=get_config().extraction_stuck_seconds)
    with new_session() as s:
        stuck = list(s.execute(
            select(AiExtraction.id, AiExtraction.attempts, AiExtraction.owner_id)
            .where(AiExtraction.status == ExtractionStatus.PROCESSING.value, AiExtraction.processing_started_at < limit)
        ).all())
    done = 0
    for extraction_id, attempt, owner_id in stuck:
        with unit_of_work() as uow:
            if conditional_update(uow.session, AiExtraction, AiExtraction.id == extraction_id, AiExtraction.attempts == attempt,
                                  AiExtraction.status == ExtractionStatus.PROCESSING.value,
                                  status=ExtractionStatus.FAILED.value, failure_code=FailureCode.INTERRUPTED.value,
                                  worker_lease_until=None, updated_at=utcnow()):
                na.notify(uow.session, [owner_id], na.EventCode.EXTRACTION_FAILED, {"failure_code": FailureCode.INTERRUPTED.value},
                          ("EXTRACTION", extraction_id))
                done += 1
    return done


@periodic("aidie_stuck_extractions", CronTrigger(minute="*", timezone=AMMAN))
def stuck_extractions() -> None:
    n = fail_stuck()
    if n:
        log.info("stuck extractions: %d marked FAILED INTERRUPTED", n)
