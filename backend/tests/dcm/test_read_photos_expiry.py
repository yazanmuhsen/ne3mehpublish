"""Read side (PFR-DCM-01/02), photos (FR-DCM-07, GR-12) and expiry (FR-DCM-06, GR-09, AC-DCM-40)."""

from __future__ import annotations

import uuid

from sqlalchemy import select

from app.core.auth.models import Account, AccountStatus, Category as OrgCategory, Role
from app.core.db import new_session, unit_of_work
from app.core.jobs.scheduler import registered_tasks
from app.modules.dcm import rules, transitions as T, views
from app.modules.dcm.jobs import expire_due_offers
from app.modules.dcm.models import Offer, OfferEditChange, OfferStatusLog
from app.modules.na.models import Notification
from app.seed import SAMPLE_PDF
from tests.conftest import login, make_account, set_status
from tests.dcm.conftest import draft_source, PNG, TODAY, code, create, d


def _add_photo(client, h, offer_id, data=PNG, name="p.png", ctype="image/png"):  # noqa: ANN001, ANN202
    return client.post(f"/api/v1/offers/{offer_id}/photos", headers=h, files={"file": (name, data, ctype)})


# ---- PFR-DCM-01 list, detail, history ------------------------------------------------------------------------


def test_pfr_dcm_01_own_list_newest_first_no_drafts_effective_filter(client, donor, fixed_clock):
    acc, h = donor
    first = create(client, h, item_name="First", availability_end=d(1), expiry_date=d(1))
    fixed_clock.advance(minutes=1)
    second = create(client, h, item_name="Second")
    with unit_of_work() as uow:
        T.create_draft(uow.session, acc.id, rules.OfferData(item_name="Draft"), draft_source(uow.session, acc.id))
    create(client, login(client, make_account()), item_name="Someone else's")
    body = client.get("/api/v1/offers/mine", headers=h).json()
    assert [i["item_name"] for i in body["items"]] == ["Second", "First"] and body["total"] == 2  # no Drafts, own only
    assert body["items"][0]["quantity"] == "40.00" and body["page_size"] == 20
    fixed_clock.advance(days=2)  # "First" ended yesterday → effectively EXPIRED
    h = login(client, acc)
    expired = client.get("/api/v1/offers/mine?status=EXPIRED", headers=h).json()["items"]
    available = client.get("/api/v1/offers/mine?status=AVAILABLE", headers=h).json()["items"]
    assert [i["id"] for i in expired] == [first["id"]] and [i["id"] for i in available] == [second["id"]]
    assert expired[0]["status"] == "EXPIRED"
    assert client.get("/api/v1/offers/mine?status=DRAFT", headers=h).status_code == 400


def test_gr_13_twenty_per_page(client, donor):
    _, h = donor
    for _ in range(21):
        create(client, h)
    p1 = client.get("/api/v1/offers/mine", headers=h).json()
    p2 = client.get("/api/v1/offers/mine?page=2", headers=h).json()
    assert (len(p1["items"]), len(p2["items"]), p1["total"]) == (20, 1, 21)


def test_pfr_dcm_01_detail_owner_and_admin_others_not_found(client, donor, receiver):
    acc, h = donor
    o = create(client, h)
    mine = client.get(f"/api/v1/offers/{o['id']}", headers=h).json()["offer"]
    assert mine["allowed_actions"] == ["EDIT", "CANCEL", "ADD_PHOTO", "REMOVE_PHOTO"] and mine["pending_proposals_count"] == 0
    admin = client.get(f"/api/v1/offers/{o['id']}", headers=login(client, make_account(role=Role.ADMIN))).json()["offer"]
    assert admin["pickup_address_text"] == "12 Rainbow St, Amman" and admin["allowed_actions"] == []
    assert code(client.get(f"/api/v1/offers/{o['id']}", headers=login(client, make_account()))) == "NOT_FOUND"  # another donor
    assert code(client.get(f"/api/v1/offers/{o['id']}", headers=receiver[1])) == "FORBIDDEN"  # not a Donator
    with unit_of_work() as uow:
        draft = T.create_draft(uow.session, acc.id, rules.OfferData(item_name="Draft"), draft_source(uow.session, acc.id)).id
    assert code(client.get(f"/api/v1/offers/{draft}", headers=login(client, make_account(role=Role.ADMIN)))) == "NOT_FOUND"


def test_pfr_dcm_01_history_with_actor_names(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    fixed_clock.advance(seconds=1)
    client.patch(f"/api/v1/offers/{o['id']}", headers=h, json={"expected_version": 1, "category": "PACKAGED_FOOD", "handling": {"fits_passenger_car": True}})
    fixed_clock.advance(seconds=1)
    client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h, json={"reason": "Gone"})
    body = client.get(f"/api/v1/offers/{o['id']}/history", headers=h).json()
    assert [(x["event"], x["actor_name"], x["reason"]) for x in body["status_history"]] == [("CANCELLED", "Test Org", "Gone"), ("CREATED", "Test Org", None)]
    [edit] = body["edit_history"]
    assert [c["field"] for c in edit["changes"]] == ["category", "handling"]
    assert edit["changes"][1]["new_value"] == "refrigerated=yes, sealed_packaging=-, fits_passenger_car=yes"
    assert code(client.get(f"/api/v1/offers/{o['id']}/history", headers=login(client, make_account()))) == "NOT_FOUND"


# ---- PFR-DCM-02 visibility ----------------------------------------------------------------------------------


def test_pfr_dcm_02_public_view_rules(client, donor, receiver, fixed_clock):
    acc, h = donor
    o = create(client, h)
    with new_session() as s:
        offer, owner = s.get(Offer, uuid.UUID(o["id"])), s.get(Account, acc.id)
        charity = s.get(Account, receiver[0].id)
        volunteer = s.get(Account, make_account(category=OrgCategory.SCHOOL).id)
        assert rules.offer_visibility(s, owner, offer) == rules.Visibility.PICKUP
        assert rules.offer_visibility(s, charity, offer) == rules.Visibility.PUBLIC  # Approved Receiver, Available offer
        assert rules.offer_visibility(s, volunteer, offer) == rules.Visibility.NONE
        public = views.offer_public_out(s, offer)
        assert "pickup_address_text" not in public and "pickup_latitude" not in public and public["quantity"] == "40.00"
    set_status(acc.id, AccountStatus.SUSPENDED)  # a restricted owner's offers are hidden without a status change
    with new_session() as s:
        offer, owner, charity = s.get(Offer, uuid.UUID(o["id"])), s.get(Account, acc.id), s.get(Account, receiver[0].id)
        assert rules.offer_visibility(s, charity, offer) == rules.Visibility.NONE
        assert offer.status == "AVAILABLE" and rules.is_matchable(offer, owner) is False


def test_ac_dcm_40_expired_offer_is_not_matchable_before_the_job(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    with new_session() as s:
        assert rules.is_matchable(s.get(Offer, uuid.UUID(o["id"])), s.get(Account, acc.id))
    fixed_clock.advance(days=2)  # day 2 = the end date: still available
    with new_session() as s:
        assert rules.is_matchable(s.get(Offer, uuid.UUID(o["id"])), s.get(Account, acc.id))
        assert s.execute(select(Offer.id).where(rules.active_offer_clause(TODAY.replace(day=23)))).scalars().all() == [uuid.UUID(o["id"])]
    fixed_clock.advance(days=1)  # day 3: past the end date
    with new_session() as s:
        offer = s.get(Offer, uuid.UUID(o["id"]))
        assert offer.status == "AVAILABLE" and rules.effective_status(offer) == "EXPIRED"
        assert not rules.is_matchable(offer, s.get(Account, acc.id))
        assert s.execute(select(Offer.id).where(rules.active_offer_clause(TODAY.replace(day=24)))).scalars().all() == []


# ---- FR-DCM-07 photos -----------------------------------------------------------------------------------------


def test_fr_dcm_07_add_and_remove_photos_logged_without_version_change(client, donor, matching):
    _, h = donor
    o = create(client, h)
    r = _add_photo(client, h, o["id"])
    assert r.status_code == 201 and r.json()["photo"]["url"].endswith("/file")
    pid = r.json()["photo"]["id"]
    detail = client.get(f"/api/v1/offers/{o['id']}", headers=h).json()["offer"]
    assert detail["version"] == 1 and [p["id"] for p in detail["photos"]] == [pid]
    assert matching.p2 == []  # proposals untouched
    assert client.get(r.json()["photo"]["url"], headers=h).content == PNG
    assert client.delete(f"/api/v1/offers/{o['id']}/photos/{pid}", headers=h).status_code == 204
    assert client.get(f"/api/v1/offers/{o['id']}", headers=h).json()["offer"]["photos"] == []
    assert client.get(r.json()["photo"]["url"], headers=h).status_code == 404  # removed
    assert client.delete(f"/api/v1/offers/{o['id']}/photos/{pid}", headers=h).status_code == 404
    with new_session() as s:
        changes = [(c.field_name, c.old_value, c.new_value) for c in s.execute(select(OfferEditChange)).scalars()]
    assert sorted(changes, key=str) == sorted([("photo", None, pid), ("photo", pid, None)], key=str)


def test_fr_dcm_07_at_most_five_photos(client, donor):
    _, h = donor
    o = create(client, h)
    for _ in range(5):
        assert _add_photo(client, h, o["id"]).status_code == 201
    r = _add_photo(client, h, o["id"])
    assert r.status_code == 409 and code(r) == "PHOTO_LIMIT_REACHED"


def test_gr_12_photo_type_and_size(client, donor):
    _, h = donor
    o = create(client, h)
    assert code(_add_photo(client, h, o["id"], SAMPLE_PDF, "p.pdf", "application/pdf")) == "FILE_TYPE_NOT_ALLOWED"
    assert _add_photo(client, h, o["id"], PNG + b"\0" * (5 * 1024 * 1024)).status_code == 413
    jpg = b"\xff\xd8\xff\xe0" + b"\0" * 64
    assert _add_photo(client, h, o["id"], jpg, "p.jpg", "image/jpeg").status_code == 201


def test_fr_dcm_07_photos_only_while_available_and_only_by_the_owner(client, donor, fixed_clock):
    acc, h = donor
    o = create(client, h)
    assert code(_add_photo(client, login(client, make_account()), o["id"])) == "NOT_FOUND"
    fixed_clock.advance(days=3)
    h = login(client, acc)
    r = _add_photo(client, h, o["id"])
    assert r.status_code == 409 and r.json()["error"]["current_status"] == "EXPIRED"


def test_pfr_dcm_02_photo_file_for_receivers_of_visible_offers_only(client, donor, receiver):
    acc, h = donor
    o = create(client, h)
    url = _add_photo(client, h, o["id"]).json()["photo"]["url"]
    assert client.get(url, headers=receiver[1]).content == PNG
    assert client.get(url, headers=login(client, make_account(category=OrgCategory.SCHOOL))).status_code == 403
    assert client.get(url, headers=login(client, make_account())).status_code == 404  # another donor
    client.post(f"/api/v1/offers/{o['id']}/cancel", headers=h)
    assert client.get(url, headers=receiver[1]).status_code == 404  # no longer Available, not involved
    assert client.get(url, headers=h).content == PNG


# ---- FR-DCM-06 expiry job -------------------------------------------------------------------------------------


def test_fr_dcm_06_job_records_expiry_cancels_proposals_and_notifies(client, donor, matching, fixed_clock):
    acc, h = donor
    charity = make_account(category=OrgCategory.CHARITY)
    matching.recipients = [charity.id]
    o = create(client, h)
    keep = create(client, h, availability_end=d(5), expiry_date=d(5))
    fixed_clock.advance(days=3)
    assert expire_due_offers() == 1
    assert expire_due_offers() == 0  # idempotent
    with new_session() as s:
        assert s.get(Offer, uuid.UUID(o["id"])).status == "EXPIRED"
        assert s.get(Offer, uuid.UUID(keep["id"])).status == "AVAILABLE"
        log = s.execute(select(OfferStatusLog).where(OfferStatusLog.event == "EXPIRED")).scalar_one()
        notes = {(n.recipient_id, n.event_code) for n in s.execute(select(Notification)).scalars()}
    assert (log.actor_type, log.actor_id) == ("SYSTEM", None)
    assert matching.p2[-1] == (uuid.UUID(o["id"]), "OFFER_EXPIRED")
    assert notes == {(acc.id, "OFFER_EXPIRED"), (charity.id, "PROPOSAL_CANCELLED")}


def test_fr_dcm_06_expiry_runs_hourly_in_amman():
    task = registered_tasks()["dcm_offer_expiry_hourly"]
    assert str(task.trigger.timezone) == "Asia/Amman"
    assert {f.name: str(f) for f in task.trigger.fields}["minute"] == "5"
