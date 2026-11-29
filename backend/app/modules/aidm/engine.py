"""Module 2.5 matching runs (FR-AIDM-01…04, BR-AIDM-30; SD §7.4, §12.3).

A run reads the matching settings once at its start, finds candidates (status, category, distance box),
applies the hard rules, drops pairs that cannot reach the minimum even with S = 1, asks the AI
"same item type?" for the rest in one batch (outside any transaction), scores each pair and saves the
proposals at or above the minimum — each in its own transaction after re-checking that the offer
version, request version and matched quantity are unchanged (else discarded and re-run, C14). Pairs that
reach the minimum only with S = 1 while the AI is down or answered invalidly are deferred (C3).
One grouped MATCH_PROPOSED per account per run.
"""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Any

from sqlalchemy import and_, or_, select, text, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.ai import get_ai
from app.core.ai.interface import AiError, SameTypeAnswer, SameTypePair
from app.core.audit import ActorType
from app.core.auth.models import Account
from app.core.clock import amman_date_of, utcnow
from app.core.db import lock_in_order, new_session, unit_of_work
from app.core.settings import get_matching_settings
from app.modules import na
from app.modules.aidie import masking
from app.modules.aidm import internal as I
from app.modules.aidm import scoring as S
from app.modules.aidm.models import (
    DeferredPair,
    DeferredStatus,
    DonationMatch,
    MatchEvent,
    MatchingRetryState,
    MatchingRun,
    MatchStatus,
    RunKind,
    RunStatus,
    SuitabilitySource,
)
from app.modules.cnm import rules as cnm_rules
from app.modules.cnm.models import Request, RequestWindow
from app.modules.dcm import rules as dcm_rules
from app.modules.dcm.models import Offer, OfferWindow

log = logging.getLogger("ne3meh.aidm.engine")

RETRY_TARGET = uuid.UUID(int=0)  # the RETRY run has no target; one fixed id keeps it coalesced
INVALID_RETRY = timedelta(minutes=15)
MAX_INVALID = 3
AVAILABILITY_PAIR = SameTypePair(pair_key="availability-check", category_code="PACKAGED_FOOD",
                                 offer_item_name="rice", request_item_name="rice")


# ---- snapshots (what was scored) ---------------------------------------------------------------------------


@dataclass(frozen=True)
class OfferSnap:
    id: uuid.UUID
    owner_id: uuid.UUID
    version: int
    category: str
    item_name: str | None
    quantity: Decimal
    unit: str
    lat: float
    lon: float
    handling: dict[str, bool | None]
    windows: list[S.Window]


@dataclass(frozen=True)
class RequestSnap:
    id: uuid.UUID
    owner_id: uuid.UUID
    version: int
    matched: Decimal
    remaining: Decimal
    category: str
    item_name: str | None
    unit: str
    urgency: str
    lat: float
    lon: float
    required: dict[str, bool]
    windows: list[S.Window]


def offer_snap(session: Session, o: Offer) -> OfferSnap:
    ws = session.execute(select(OfferWindow).where(OfferWindow.offer_id == o.id, OfferWindow.removed_at.is_(None))).scalars()
    return OfferSnap(o.id, o.owner_id, o.version, o.category, o.item_name, o.quantity, o.unit, o.pickup_latitude, o.pickup_longitude,
                     {"refrigerated": o.handling_refrigerated, "sealed_packaging": o.handling_sealed_packaging,
                      "fits_passenger_car": o.handling_fits_passenger_car},
                     [S.Window(w.date, w.start_time, w.end_time) for w in ws])


def request_snap(session: Session, r: Request) -> RequestSnap:
    ws = session.execute(select(RequestWindow).where(RequestWindow.request_id == r.id, RequestWindow.removed_at.is_(None))).scalars()
    return RequestSnap(r.id, r.owner_id, r.version, r.matched_quantity, cnm_rules.remaining(r), r.category, r.item_name, r.unit, r.urgency,
                       r.latitude, r.longitude,
                       {"refrigerated": r.req_refrigerated, "sealed_packaging": r.req_sealed_packaging,
                        "fits_passenger_car": r.req_fits_passenger_car},
                       [S.Window(w.date, w.start_time, w.end_time) for w in ws])


@dataclass
class Candidate:
    offer: OfferSnap
    request: RequestSnap
    distance: Decimal
    best: S.Overlap
    viable_until: datetime
    fit: str
    base: S.Components  # S = 1 (the upper bound); the real S is set later
    key: str = ""
    s: Decimal = S.ONE
    source: str = SuitabilitySource.AI.value
    ai_reason: str | None = None
    deferred_id: uuid.UUID | None = None

    def scored(self, w: S.Weights, s: Decimal) -> Decimal:
        return S.score(self.base.with_s(s), w)


@dataclass
class Outcome:
    proposed: list[DonationMatch] = field(default_factory=list)
    notify: dict[uuid.UUID, int] = field(default_factory=dict)


# ---- candidates and hard rules (FR-AIDM-02) ----------------------------------------------------------------


def _pairs_state(session: Session, pairs: list[tuple[uuid.UUID, uuid.UUID]]) -> tuple[set, set]:
    """(pairs with a stored open-or-confirmed match, blocked pairs)."""
    if not pairs:
        return set(), set()
    offers = {p[0] for p in pairs}
    requests = {p[1] for p in pairs}
    rows = session.execute(
        select(DonationMatch).where(DonationMatch.offer_id.in_(offers), DonationMatch.request_id.in_(requests))
    ).scalars().all()
    taken, blocked = set(), set()
    for m in rows:
        key = (m.offer_id, m.request_id)
        if m.status in (*I.OPEN_STATUSES, MatchStatus.CONFIRMED.value):
            taken.add(key)
        if m.status in (MatchStatus.REJECTED.value, MatchStatus.EXPIRED.value) or I.effective_status(m) == MatchStatus.EXPIRED.value:
            blocked.add(key)
    return taken, blocked


def evaluate(o: OfferSnap, r: RequestSnap, cfg: Any, now: datetime) -> Candidate | None:
    """Hard rules and the components with S = 1, or None when the pair fails a rule."""
    if o.category != r.category or o.owner_id == r.owner_id or r.remaining <= 0:
        return None
    distance = S.haversine_km(o.lat, o.lon, r.lat, r.lon)
    if distance > cfg.max_distance_km:
        return None
    if not S.handling_ok(r.required, o.handling):
        return None
    found = S.overlaps(o.windows, r.windows, now, cfg.min_handoff_overlap_minutes)
    if not found:
        return None
    q, fit = S.quantity_component(o.quantity, o.unit, r.remaining, r.unit)
    base = S.Components(S.ONE, q, S.location_component(distance, cfg.near_distance_km, cfg.max_distance_km), S.ONE,
                        S.urgency_component(r.urgency))
    return Candidate(o, r, distance, S.best_overlap(found), S.viable_until(found), fit, base)


def _eligible_offer(session: Session, offer_id: uuid.UUID, today: date) -> Offer | None:
    o = session.get(Offer, offer_id)
    if o is None:
        return None
    owner = session.get(Account, o.owner_id)
    return o if owner is not None and dcm_rules.is_matchable(o, owner, today) else None


def _eligible_request(session: Session, request_id: uuid.UUID, today: date) -> Request | None:
    r = session.get(Request, request_id)
    if r is None:
        return None
    owner = session.get(Account, r.owner_id)
    return r if owner is not None and cnm_rules.is_matchable(r, owner, today) else None


def _for_offer(session: Session, o: Offer, cfg: Any, today: date) -> list[tuple[OfferSnap, RequestSnap]]:
    lo_lat, hi_lat, lo_lon, hi_lon = S.bounding_box(o.pickup_latitude, o.pickup_longitude, cfg.max_distance_km)
    rs = session.execute(
        select(Request).where(cnm_rules.active_request_clause(today), Request.category == o.category, Request.owner_id != o.owner_id,
                              Request.latitude.between(lo_lat, hi_lat), Request.longitude.between(lo_lon, hi_lon))
        .order_by(Request.created_at, Request.id)
    ).scalars().all()
    snap = offer_snap(session, o)
    return [(snap, request_snap(session, r)) for r in rs]


def _for_request(session: Session, r: Request, cfg: Any, today: date) -> list[tuple[OfferSnap, RequestSnap]]:
    lo_lat, hi_lat, lo_lon, hi_lon = S.bounding_box(r.latitude, r.longitude, cfg.max_distance_km)
    os_ = session.execute(
        select(Offer).where(dcm_rules.active_offer_clause(today), Offer.category == r.category, Offer.owner_id != r.owner_id,
                            Offer.pickup_latitude.between(lo_lat, hi_lat), Offer.pickup_longitude.between(lo_lon, hi_lon))
        .order_by(Offer.created_at, Offer.id)
    ).scalars().all()
    snap = request_snap(session, r)
    return [(offer_snap(session, o), snap) for o in os_]


def gather(session: Session, kind: str, target: uuid.UUID, cfg: Any, now: datetime) -> list[Candidate]:
    """Every pair of the run's target that passes the hard rules (deduplicated)."""
    today = amman_date_of(now)
    raw: list[tuple[OfferSnap, RequestSnap]] = []
    if kind == RunKind.OFFER:
        o = _eligible_offer(session, target, today)
        raw = _for_offer(session, o, cfg, today) if o else []
    elif kind == RunKind.REQUEST:
        r = _eligible_request(session, target, today)
        raw = _for_request(session, r, cfg, today) if r else []
    elif kind == RunKind.ACCOUNT:
        for o in session.execute(select(Offer).where(Offer.owner_id == target, dcm_rules.active_offer_clause(today))).scalars():
            raw += _for_offer(session, o, cfg, today)
        for r in session.execute(select(Request).where(Request.owner_id == target, cnm_rules.active_request_clause(today))).scalars():
            raw += _for_request(session, r, cfg, today)
    seen: dict[tuple[uuid.UUID, uuid.UUID], tuple[OfferSnap, RequestSnap]] = {}
    for o, r in raw:
        seen.setdefault((o.id, r.id), (o, r))
    taken, blocked = _pairs_state(session, list(seen))
    out = []
    for key, (o, r) in seen.items():
        if key in taken or key in blocked:
            continue
        c = evaluate(o, r, cfg, now)
        if c is not None:
            out.append(c)
    return out


# ---- the AI (C2, C3) ------------------------------------------------------------------------------------------


def ask_ai(cands: list[Candidate]) -> dict[str, SameTypeAnswer] | None:
    """One batched same_type call with masked names (GR-16). None = the AI is down (whole call failed)."""
    if not cands:
        return {}
    pairs = []
    for i, c in enumerate(cands):
        c.key = f"p{i}"
        pairs.append(SameTypePair(pair_key=c.key, category_code=c.offer.category, offer_item_name=masking.mask(c.offer.item_name or ""),
                                  request_item_name=masking.mask(c.request.item_name or "")))
    try:
        return get_ai().same_type(pairs)
    except AiError as e:
        log.warning("same_type failed: %s", e)
        return None
    except Exception:  # noqa: BLE001 - any provider failure is "AI down", never an error for the run
        log.exception("same_type raised")
        return None


def valid_answer(a: SameTypeAnswer | None) -> bool:
    return a is not None and isinstance(a.same_type, bool) and a.source == "AI"


def clean_reason(a: SameTypeAnswer) -> str | None:
    r = (a.reason or "").strip()
    return r if 0 < len(r) <= 200 else None


# ---- saving --------------------------------------------------------------------------------------------------


def save_proposal(c: Candidate, cfg: Any, run_id: uuid.UUID | None, kind: str) -> DonationMatch | None:
    """One transaction: lock offer → request, re-check (C14, FR-AIDM-02), insert the match + log."""
    w = S.Weights.of(cfg)
    comps = c.base.with_s(c.s)
    total = S.score(comps, w)
    try:
        with unit_of_work() as uow:
            s = uow.session
            locked = lock_in_order(s, [(Offer, c.offer.id), (Request, c.request.id)])
            o, r = locked[(Offer, c.offer.id)], locked[(Request, c.request.id)]
            now = utcnow()
            today = amman_date_of(now)
            if o is None or r is None:
                return None
            if o.version != c.offer.version or r.version != c.request.version or r.matched_quantity != c.request.matched:
                I.request_matching(s, RunKind.OFFER, o.id)  # discarded and re-run from current values (C14)
                return None
            owner_o, owner_r = s.get(Account, o.owner_id), s.get(Account, r.owner_id)
            if not (dcm_rules.is_matchable(o, owner_o, today) and cnm_rules.is_matchable(r, owner_r, today)):
                return None
            taken, blocked = _pairs_state(s, [(o.id, r.id)])
            if taken or blocked:
                return None
            m = DonationMatch(
                offer_id=o.id, request_id=r.id, donor_id=o.owner_id, receiver_id=r.owner_id, status=MatchStatus.PENDING.value,
                score=total, comp_s=comps.s, comp_q=comps.q, comp_l=comps.l, comp_a=comps.a, comp_u=comps.u,
                w_s=w.s, w_q=w.q, w_l=w.l, w_a=w.a, w_u=w.u, min_score_used=cfg.min_match_score, quantity_fit=c.fit,
                suitability_source=c.source, ai_reason=c.ai_reason, distance_km=c.distance,
                offer_version_used=o.version, request_version_used=r.version, remaining_used=c.request.remaining,
                best_overlap_date=c.best.day, best_overlap_start=c.best.start, best_overlap_end=c.best.end,
                best_overlap_minutes=c.best.minutes, viable_until=c.viable_until,
                expires_at=now + timedelta(hours=cfg.proposal_response_hours), run_id=run_id, updated_at=now,
            )
            s.add(m)
            s.flush()
            from app.core.audit import write_status_log
            from app.modules.aidm.models import MatchStatusLog

            write_status_log(s, MatchStatusLog, match_id=m.id, from_status=None, to_status=MatchStatus.PENDING.value,
                             event=MatchEvent.PROPOSED.value, actor_type=ActorType.SYSTEM, actor_id=None)
            s.execute(update(DeferredPair).where(DeferredPair.offer_id == o.id, DeferredPair.request_id == r.id,
                                                 DeferredPair.status == DeferredStatus.PENDING.value)
                      .values(status=DeferredStatus.RESOLVED_FALLBACK.value if c.source != SuitabilitySource.AI else DeferredStatus.RESOLVED_PROPOSED.value,
                              resolved_at=now, match_id=m.id))
            s.expunge(m)
            return m
    except IntegrityError:  # a concurrent run created the pair first (match_pair_open_uq)
        log.info("pair %s/%s already proposed", c.offer.id, c.request.id)
        return None


def defer(c: Candidate, invalid: bool) -> None:
    """BR-AIDM-30: one PENDING row per pair. AI down → waits for recovery; invalid → 15 min."""
    now = utcnow()
    with unit_of_work() as uow:
        uow.session.execute(
            insert(DeferredPair).values(id=uuid.uuid4(), offer_id=c.offer.id, request_id=c.request.id, status=DeferredStatus.PENDING.value,
                                        invalid_attempts=1 if invalid else 0, next_try_at=now + INVALID_RETRY if invalid else None,
                                        created_at=now)
            .on_conflict_do_nothing(index_elements=["offer_id", "request_id"], index_where=text("status = 'PENDING'"))
        )


def mark_ai_down() -> None:
    """First failure → wait 5 min before the first availability check (C4)."""
    now = utcnow()
    with unit_of_work() as uow:
        st = lock_in_order(uow.session, [(MatchingRetryState, 1)])[(MatchingRetryState, 1)]
        if st is not None and st.ai_available:
            st.ai_available = False
            st.wait_step = 0
            st.down_since = now
            st.next_check_at = now + timedelta(minutes=S.next_wait_minutes(0))
            st.updated_at = now


# ---- a run --------------------------------------------------------------------------------------------------


def decide(cands: list[Candidate], answers: dict[str, SameTypeAnswer] | None, cfg: Any) -> tuple[list[Candidate], list[tuple[Candidate, bool]]]:
    """Set S and its source per pair; returns (to propose, to defer with invalid?)."""
    w = S.Weights.of(cfg)
    minimum = Decimal(cfg.min_match_score)
    propose, deferred = [], []
    for c in cands:
        if not (c.offer.item_name and c.request.item_name):
            c.s, c.source = S.HALF, SuitabilitySource.CATEGORY_ONLY.value
        else:
            a = None if answers is None else answers.get(c.key)
            if valid_answer(a):
                c.s, c.source, c.ai_reason = (S.ONE if a.same_type else S.HALF), SuitabilitySource.AI.value, clean_reason(a)  # type: ignore[union-attr]
            else:
                c.s, c.source = S.HALF, SuitabilitySource.FALLBACK.value
                if c.scored(w, S.HALF) < minimum:
                    deferred.append((c, answers is not None))  # reaches the minimum only with S = 1
                    continue
        if c.scored(w, c.s) >= minimum:
            propose.append(c)
    return propose, deferred


def run_pairs(cands: list[Candidate], cfg: Any, run_id: uuid.UUID | None, kind: str) -> Outcome:
    w = S.Weights.of(cfg)
    minimum = Decimal(cfg.min_match_score)
    cands = [c for c in cands if c.scored(w, S.ONE) >= minimum]  # never reaches the AI otherwise
    ask = [c for c in cands if c.offer.item_name and c.request.item_name]
    answers = ask_ai(ask)
    if answers is None and ask:
        mark_ai_down()
    propose, deferred = decide(cands, answers, cfg)
    for c, invalid in deferred:
        defer(c, invalid)
    out = Outcome()
    for c in propose:
        m = save_proposal(c, cfg, run_id, kind)
        if m is not None:
            out.proposed.append(m)
            for a in (m.donor_id, m.receiver_id):
                out.notify[a] = out.notify.get(a, 0) + 1
    return out


def process_run(run_id: uuid.UUID, kind: str, target: uuid.UUID) -> int:
    """Runs one matching run; returns the number of proposals created."""
    session = new_session()
    try:
        cfg = get_matching_settings(session)  # read once at the start (PFR-AIDM-04)
        now = utcnow()
        if kind == RunKind.RETRY:
            session.close()
            out = retry_deferred(cfg, run_id)
        else:
            cands = gather(session, kind, target, cfg, now)
            session.close()
            out = run_pairs(cands, cfg, run_id, kind)
    finally:
        session.close()
    with unit_of_work() as uow:
        for account_id, count in sorted(out.notify.items()):
            na.notify(uow.session, [account_id], "MATCH_PROPOSED", {"count": count}, ("MATCHES", run_id), dedupe_extra=str(account_id))
        uow.session.execute(update(MatchingRun).where(MatchingRun.id == run_id)
                            .values(status=RunStatus.DONE.value, finished_at=utcnow(), proposals_created=len(out.proposed),
                                    settings_version=cfg.version, lease_until=None))
    return len(out.proposed)


# ---- deferred pairs (BR-AIDM-30, TR9) ------------------------------------------------------------------------


def retry_deferred(cfg: Any, run_id: uuid.UUID | None) -> Outcome:
    """Recompute each due PENDING pair from current values; propose it or close it."""
    now = utcnow()
    w = S.Weights.of(cfg)
    minimum = Decimal(cfg.min_match_score)
    session = new_session()
    try:
        st = session.get(MatchingRetryState, 1)
        due_clause = DeferredPair.next_try_at <= now
        if st is not None and st.ai_available:
            due_clause = or_(due_clause, DeferredPair.next_try_at.is_(None))
        rows = session.execute(select(DeferredPair).where(DeferredPair.status == DeferredStatus.PENDING.value, due_clause)
                               .order_by(DeferredPair.created_at)).scalars().all()
        today = amman_date_of(now)
        live: list[Candidate] = []
        closed: dict[uuid.UUID, str] = {}
        invalid_count = {row.id: row.invalid_attempts for row in rows}
        for row in rows:
            o, r = _eligible_offer(session, row.offer_id, today), _eligible_request(session, row.request_id, today)
            c = None
            if o is not None and r is not None:
                taken, blocked = _pairs_state(session, [(o.id, r.id)])
                if not taken and not blocked:
                    c = evaluate(offer_snap(session, o), request_snap(session, r), cfg, now)
            if c is None:
                closed[row.id] = DeferredStatus.INELIGIBLE.value
            elif c.scored(w, S.ONE) < minimum:
                closed[row.id] = DeferredStatus.RESOLVED_NO_MATCH.value
            else:
                c.deferred_id = row.id
                live.append(c)
    finally:
        session.close()

    ask = [c for c in live if c.offer.item_name and c.request.item_name]
    answers = ask_ai(ask)
    if answers is None and ask:
        mark_ai_down()
    out = Outcome()
    waiting: dict[uuid.UUID, dict[str, Any]] = {}
    for c in live:
        if not (c.offer.item_name and c.request.item_name):
            c.s, c.source = S.HALF, SuitabilitySource.CATEGORY_ONLY.value
        elif answers is None:
            if c.scored(w, S.HALF) >= minimum:
                c.s, c.source = S.HALF, SuitabilitySource.FALLBACK.value
            else:
                waiting[c.deferred_id] = {"next_try_at": None}  # waits for the AI
                continue
        else:
            a = answers.get(c.key)
            if valid_answer(a):
                c.s, c.source, c.ai_reason = (S.ONE if a.same_type else S.HALF), SuitabilitySource.AI.value, clean_reason(a)  # type: ignore[union-attr]
            else:
                tries = invalid_count[c.deferred_id] + 1
                if tries < MAX_INVALID:
                    waiting[c.deferred_id] = {"invalid_attempts": tries, "next_try_at": now + INVALID_RETRY}
                    continue
                c.s, c.source = S.HALF, SuitabilitySource.CATEGORY_ONLY.value  # resolved as category-only (C1)
                invalid_count[c.deferred_id] = tries
        if c.scored(w, c.s) < minimum:
            closed[c.deferred_id] = DeferredStatus.RESOLVED_NO_MATCH.value
            continue
        m = save_proposal(c, cfg, run_id, RunKind.RETRY)
        if m is None:
            closed[c.deferred_id] = DeferredStatus.INELIGIBLE.value
            continue
        out.proposed.append(m)
        for a in (m.donor_id, m.receiver_id):
            out.notify[a] = out.notify.get(a, 0) + 1
    with unit_of_work() as uow:
        for row_id, status in closed.items():
            uow.session.execute(update(DeferredPair).where(DeferredPair.id == row_id, DeferredPair.status == DeferredStatus.PENDING.value)
                                .values(status=status, resolved_at=now, invalid_attempts=min(invalid_count.get(row_id, 0), MAX_INVALID)))
        for row_id, values in waiting.items():
            uow.session.execute(update(DeferredPair).where(DeferredPair.id == row_id, DeferredPair.status == DeferredStatus.PENDING.value)
                                .values(**values))
    return out


def availability_check() -> bool:
    """One harmless test pair (BR-AIDM-30). True when the AI gave a valid answer."""
    try:
        answers = get_ai().same_type([AVAILABILITY_PAIR])
    except Exception:  # noqa: BLE001
        return False
    return valid_answer(answers.get(AVAILABILITY_PAIR.pair_key))


def deferred_tick() -> str:
    """Every minute (P13): while the AI is down, one availability check when the wait is over (5, 10,
    20, 40, 60 min); on recovery, or when pairs are due while it is up, queue one RETRY run (TR9)."""
    now = utcnow()
    with new_session() as s:
        st = s.get(MatchingRetryState, 1)
        if st is None:
            return "no-state"
        available, step, next_check = st.ai_available, st.wait_step, st.next_check_at
    if not available:
        if next_check is not None and next_check > now:
            return "waiting"
        ok = availability_check()
        with unit_of_work() as uow:
            row = lock_in_order(uow.session, [(MatchingRetryState, 1)])[(MatchingRetryState, 1)]
            row.last_check_at = now
            row.updated_at = now
            if ok:
                row.ai_available, row.wait_step, row.next_check_at, row.down_since = True, 0, None, None
                I.request_matching(uow.session, RunKind.RETRY, RETRY_TARGET)  # TR9
                return "recovered"
            row.wait_step = min(step + 1, len(S.DEFERRED_WAITS_MIN) - 1)
            row.next_check_at = now + timedelta(minutes=S.next_wait_minutes(row.wait_step))
            return "still-down"
    with unit_of_work() as uow:
        due = uow.session.execute(
            select(DeferredPair.id).where(DeferredPair.status == DeferredStatus.PENDING.value,
                                          or_(DeferredPair.next_try_at.is_(None), DeferredPair.next_try_at <= now)).limit(1)
        ).first()
        if due is not None:
            I.request_matching(uow.session, RunKind.RETRY, RETRY_TARGET)
            return "queued"
    return "idle"


# ---- proposal expiry / window end (P12) -----------------------------------------------------------------------


def expire_matches() -> int:
    """Every minute: record open matches past their closing time (GR-09 already applies them on read)."""
    now = utcnow()
    with new_session() as s:
        ids = s.execute(select(DonationMatch.id).where(DonationMatch.status.in_(I.OPEN_STATUSES),
                                                       or_(DonationMatch.expires_at <= now, DonationMatch.viable_until <= now))
                        .order_by(DonationMatch.id)).scalars().all()
    done = 0
    for match_id in ids:
        with unit_of_work() as uow:
            m = I.lock_match(uow.session, match_id)
            recipients = I.record_effective_close(uow.session, m)
            for r in recipients:
                na.notify(uow.session, [r.account_id], r.event, r.params, r.target)
            done += 1 if recipients else 0
    return done


# ---- claiming runs ---------------------------------------------------------------------------------------------


MAX_ATTEMPTS = 5
LEASE = timedelta(minutes=2)


def claim_run() -> tuple[uuid.UUID, str, uuid.UUID] | None:
    now = utcnow()
    with unit_of_work() as uow:
        run = uow.session.execute(
            select(MatchingRun).where(or_(MatchingRun.status == RunStatus.QUEUED.value,
                                          and_(MatchingRun.status == RunStatus.RUNNING.value, MatchingRun.lease_until < now)))
            .order_by(MatchingRun.created_at).limit(1).with_for_update(skip_locked=True)
        ).scalar_one_or_none()
        if run is None:
            return None
        run.status = RunStatus.RUNNING.value
        run.attempts += 1
        run.started_at = now
        run.lease_until = now + LEASE
        return run.id, run.kind, run.target_id or RETRY_TARGET


def fail_run(run_id: uuid.UUID, error: str) -> None:
    """Unexpected error: re-queued (attempts + 1), FAILED after 5 (SD §12.3)."""
    with unit_of_work() as uow:
        run = lock_in_order(uow.session, [(MatchingRun, run_id)])[(MatchingRun, run_id)]
        if run is None or run.status != RunStatus.RUNNING:
            return
        run.last_error = error[:500]
        run.lease_until = None
        if run.attempts >= MAX_ATTEMPTS:
            run.status, run.finished_at = RunStatus.FAILED.value, utcnow()
            log.error("matching run %s failed after %s attempts: %s", run_id, run.attempts, error)
            return
        queued = uow.session.execute(select(MatchingRun.id).where(MatchingRun.kind == run.kind, MatchingRun.target_id == run.target_id,
                                                                  MatchingRun.status == RunStatus.QUEUED.value)).first()
        if queued is not None:  # a newer run for the same target will do the work
            run.status, run.finished_at = RunStatus.DONE.value, utcnow()
        else:
            run.status = RunStatus.QUEUED.value


def run_once() -> int:
    """Claim and process one run; returns 1 if a run was handled."""
    claimed = claim_run()
    if claimed is None:
        return 0
    run_id, kind, target = claimed
    try:
        process_run(run_id, kind, target)
    except Exception as e:  # noqa: BLE001
        log.exception("matching run %s raised", run_id)
        fail_run(run_id, repr(e))
    return 1
