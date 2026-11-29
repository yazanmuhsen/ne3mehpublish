"""2.5 triggers TR1–TR8 (FR-AIDM-01) through the real callers in 2.1 / 2.2 / 2.3 / 2.4, and the stub
provider end to end (NFR-REL-05)."""

from __future__ import annotations

from datetime import date, time
from decimal import Decimal

from app.core.db import unit_of_work
from app.modules.aidm.models import RunKind, RunStatus
from app.modules.dcm import transitions as T
from app.modules.dcm.rules import OfferData, WindowData
from tests.aidm.conftest import all_matches, match_for, offer, request, run_all, runs
from tests.dcm.conftest import draft_source


def _queued(kind: RunKind, target) -> bool:  # noqa: ANN001
    return any(r.kind == kind and str(r.target_id) == str(target) and r.status == RunStatus.QUEUED for r in runs())


def test_fr_aidm_01_tr1_tr3_offer_create_and_edit_queue_a_run(client, donor, ai):
    o = offer(client, donor[1])
    assert _queued(RunKind.OFFER, o["id"])  # TR1
    run_all()
    client.patch(f"/api/v1/offers/{o['id']}", headers=donor[1], json={"expected_version": 1, "notes": "More"})
    assert _queued(RunKind.OFFER, o["id"])  # TR3


def test_fr_aidm_01_tr4_tr5_request_create_and_edit_queue_a_run(client, charity, ai):
    r = request(client, charity[1])
    assert _queued(RunKind.REQUEST, r["id"])  # TR4
    run_all()
    client.patch(f"/api/v1/requests/{r['id']}", headers=charity[1], json={"expected_version": 1, "quantity": "25"})
    assert _queued(RunKind.REQUEST, r["id"])  # TR5


def test_fr_aidm_01_tr2_a_confirmed_draft_queues_a_run(client, donor, ai):
    acc = donor[0]
    data = OfferData(item_name="Bread", category="OTHER", quantity=Decimal("5"), unit="KG", availability_start=date(2026, 11, 21),
                     availability_end=date(2026, 11, 23), pickup_address_text="Amman", pickup_latitude=31.9, pickup_longitude=35.9,
                     windows=(WindowData(date(2026, 11, 22), time(10), time(11)),))
    with unit_of_work() as uow:
        draft_id = T.create_draft(uow.session, acc.id, OfferData(item_name="Bread", windows=()), draft_source(uow.session, acc.id)).id
    assert not _queued(RunKind.OFFER, draft_id)  # a Draft is never matched
    with unit_of_work() as uow:
        T.confirm_draft(uow.session, acc.id, draft_id, data, 1)
    assert _queued(RunKind.OFFER, draft_id)


def test_fr_aidm_01_tr8_reactivation_queues_an_account_run_and_finds_pairs(client, donor, charity, admin, ai):
    o = offer(client, donor[1])
    run_all()
    h = admin[1]
    assert client.post(f"/api/v1/admin/accounts/{charity[0].id}/suspend", headers=h, json={"reason": "Check"}).status_code == 200
    # While suspended the charity's request is not matchable (FR-AIDM-01).
    from tests.conftest import login

    assert client.post(f"/api/v1/admin/accounts/{charity[0].id}/reactivate", headers=h, json={}).status_code == 200
    assert _queued(RunKind.ACCOUNT, charity[0].id)
    r = request(client, login(client, charity[0]))
    run_all()
    assert match_for(o["id"], r["id"]) is not None


def test_nfr_rel_05_with_the_stub_provider_pairs_are_still_proposed_at_s_half(client, donor, charity):
    """No fake AI: the configured StubAi (AI down) — qualifying pairs are proposed as FALLBACK."""
    o = offer(client, donor[1], quantity="30")
    r = request(client, charity[1], urgency="HIGH", needed_by="2026-11-24")
    run_all()
    m = match_for(o["id"], r["id"])
    assert m is not None and m.suitability_source == "FALLBACK" and m.comp_s == Decimal("0.5")
    assert m.explanation_source == "TEMPLATE"
    assert len(all_matches()) == 1
