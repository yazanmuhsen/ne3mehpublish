"""Own profile, files, resubmission, change requests, public profile (FR-OVAM-02.4, 03, 05; BR-OVAM-03, 06, 09, 10, 12, 14)."""

from __future__ import annotations

import asyncio
import threading

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select
from starlette.requests import ClientDisconnect, Request

from app.core.auth.models import Account, AccountStatus, Category, Role
from app.core.db import new_session
from app.core.files import FileKind, get_file_store, receive_upload
from app.modules.ovam.models import ProfileChangeRequest
from tests.conftest import login, make_account, set_status
from tests.ovam.conftest import GIF, JPG, PDF, PNG, act, bearer, business_form, code, fields, register


def _me(client: TestClient, h: dict[str, str]) -> dict:
    return client.get("/api/v1/me", headers=h).json()["account"]


def _logo(client, h, data: bytes, name: str = "logo.png", ctype: str = "image/png"):  # noqa: ANN001, ANN202
    return client.put("/api/v1/me/logo", headers=h, files={"file": (name, data, ctype)})


def _cr(client, h, document: bytes | None = None, **data: str):  # noqa: ANN001, ANN202
    files = {"document": ("doc.pdf", document, "application/pdf")} if document else {"x": ("", b"", "text/plain")}
    return client.post("/api/v1/me/change-requests", headers=h, data=data, files=files)


# ---- editing (field table) ---------------------------------------------------------------------------------


def test_ac_ovam_21_approved_edits_contact_fields_and_logo(client):
    h = login(client, make_account())
    r = client.patch("/api/v1/me", headers=h, json={
        "phone": "0791112233", "description": "Family restaurant", "address_text": "Jabal Amman", "contact_person_name": "Rana",
    })
    assert r.status_code == 200
    acc = r.json()["account"]
    assert (acc["phone"], acc["description"], acc["address_text"], acc["contact_person_name"]) == (
        "0791112233", "Family restaurant", "Jabal Amman", "Rana")
    assert _logo(client, h, PNG).status_code == 200 and _me(client, h)["logo_url"]


def test_ac_ovam_21_independent_volunteer_edits_name_and_participants(client):
    h = login(client, make_account(category=Category.INDEPENDENT_VOLUNTEER))
    r = client.patch("/api/v1/me", headers=h, json={"name": "Helping Hands", "participant_count": 12})
    assert r.status_code == 200 and (r.json()["account"]["name"], r.json()["account"]["participant_count"]) == ("Helping Hands", 12)


def test_ac_ovam_21_pending_may_not_edit(client):
    h = login(client, make_account(status=AccountStatus.PENDING))
    r = client.patch("/api/v1/me", headers=h, json={"phone": "0791112233"})
    assert r.status_code == 403 and code(r) == "NOT_EDITABLE_IN_STATUS"
    assert code(_logo(client, h, PNG)) == "NOT_EDITABLE_IN_STATUS"


def test_ac_ovam_22_name_and_number_need_a_change_request(client):
    h = login(client, make_account())
    for body in ({"name": "New name"}, {"registration_number": "999"}):
        r = client.patch("/api/v1/me", headers=h, json=body)
        assert r.status_code == 400 and code(r) == "USE_CHANGE_REQUEST"
    assert _me(client, h)["name"] == "Test Org"


def test_br_ovam_10_email_cannot_change(client):
    h = login(client, make_account())
    r = client.patch("/api/v1/me", headers=h, json={"email": "other@test.example"})
    assert r.status_code == 400 and code(r) == "FIELD_NOT_EDITABLE" and fields(r) == {("email", "FIELD_NOT_EDITABLE")}
    for key in ("status", "role", "category", "preferred_language"):
        assert code(client.patch("/api/v1/me", headers=h, json={key: "X"})) == "FIELD_NOT_EDITABLE", key


def test_gr_08_no_op_profile_edit_changes_nothing(client):
    acc = make_account()
    h = login(client, acc)
    with new_session() as s:
        before = s.get(Account, acc.id).version
    client.patch("/api/v1/me", headers=h, json={"phone": "+962791234567"})
    with new_session() as s:
        assert s.get(Account, acc.id).version == before


# ---- files (BR-OVAM-09) ------------------------------------------------------------------------------------


def test_ac_ovam_29_logo_size_and_type_from_content(client):
    h = login(client, make_account())
    big = PNG + b"\0" * (6 * 1024 * 1024)
    r = _logo(client, h, big)
    assert r.status_code == 413 and code(r) == "FILE_TOO_LARGE"
    r = _logo(client, h, GIF, "logo.gif", "image/gif")
    assert r.status_code == 415 and code(r) == "FILE_TYPE_NOT_ALLOWED"
    r = _logo(client, h, PDF, "logo.png", "image/png")  # a PDF is not an image
    assert r.status_code == 415
    assert _logo(client, h, JPG, "logo.jpg", "image/jpeg").status_code == 200


def test_ac_ovam_29_renamed_pdf_refused(client):
    acc = make_account(status=AccountStatus.REJECTED)
    h = login(client, acc)
    r = client.put("/api/v1/me/document", headers=h, files={"file": ("licence.pdf", b"MZ not a pdf", "application/pdf")})
    assert r.status_code == 415 and code(r) == "FILE_TYPE_NOT_ALLOWED"


def test_ac_ovam_40_approved_cannot_replace_document_directly(client):
    h = login(client, make_account())
    r = client.put("/api/v1/me/document", headers=h, files={"file": ("d.pdf", PDF, "application/pdf")})
    assert r.status_code == 403 and code(r) == "NOT_EDITABLE_IN_STATUS"


def test_ac_ovam_41_interrupted_upload_leaves_nothing_and_retry_works(client):
    acc = make_account()
    h = login(client, acc)
    assert _logo(client, h, PNG).status_code == 200
    with new_session() as s:
        logo_before = s.get(Account, acc.id).logo_file_id
    store = get_file_store()
    temp_before = set((store.base / "tmp").iterdir())

    boundary = b"XyZ"
    head = b"--" + boundary + b'\r\nContent-Disposition: form-data; name="file"; filename="l.png"\r\nContent-Type: image/png\r\n\r\n'
    messages = [{"type": "http.request", "body": head + JPG, "more_body": True}, {"type": "http.disconnect"}]

    async def receive() -> dict:
        return messages.pop(0)

    scope = {"type": "http", "method": "PUT", "path": "/api/v1/me/logo", "query_string": b"",
             "headers": [(b"content-type", b"multipart/form-data; boundary=" + boundary)]}
    with pytest.raises(ClientDisconnect):
        asyncio.run(receive_upload(Request(scope, receive), FileKind.IMAGE, field_name="file"))

    assert set((store.base / "tmp").iterdir()) == temp_before  # no partial file
    with new_session() as s:
        assert s.get(Account, acc.id).logo_file_id == logo_before  # previous logo unchanged
    assert _logo(client, h, JPG, "l.jpg", "image/jpeg").status_code == 200  # the retry works
    with new_session() as s:
        assert s.get(Account, acc.id).logo_file_id != logo_before


# ---- rejection and resubmission -------------------------------------------------------------------------------


def test_ac_ovam_10_rejected_corrects_category_and_document_then_resubmits(client, admin):
    r = register(client, business_form(category="CHARITY"))
    h, account_id = bearer(r), r.json()["account"]["id"]
    act(client, admin, account_id, "reject", "Licence unreadable")
    me = _me(client, h)
    assert me["status"] == "REJECTED" and me["last_decision"]["reason"] == "Licence unreadable"
    r = client.patch("/api/v1/me", headers=h, json={"category": "SCHOOL", "registration_number": "EDU-1", "name": "Hope School"})
    assert r.status_code == 200 and (r.json()["account"]["org_type"], r.json()["account"]["kind"]) == ("VOLUNTEER_PROVIDER", "INSTITUTIONAL")
    assert client.put("/api/v1/me/document", headers=h, files={"file": ("new.pdf", PDF, "application/pdf")}).json() == {"has_document": True}
    r = client.post("/api/v1/me/resubmit", headers=h)
    assert r.status_code == 200 and r.json()["account"]["status"] == "PENDING"
    events = [x["event"] for x in client.get(f"/api/v1/admin/accounts/{account_id}", headers=admin).json()["status_history"]]
    assert events == ["RESUBMITTED", "REJECTED", "REGISTERED"]


def test_ac_ovam_10_resubmit_refused_when_new_category_misses_number_or_document(client, admin):
    r = register(client, business_form(category="INDEPENDENT_VOLUNTEER", registration_number=None, latitude=None,
                                       longitude=None, participant_count="6"), document=None)
    h = bearer(r)
    act(client, admin, r.json()["account"]["id"], "reject", "Wrong category")
    assert client.patch("/api/v1/me", headers=h, json={"category": "CHARITY"}).status_code == 200
    r = client.post("/api/v1/me/resubmit", headers=h)
    assert r.status_code == 400
    assert fields(r) == {("registration_number", "FIELD_REQUIRED"), ("document", "DOCUMENT_REQUIRED"), ("latitude", "LOCATION_REQUIRED")}
    assert _me(client, h)["status"] == "REJECTED"


def test_br_ovam_14_second_resubmit_refused(client):
    h = login(client, make_account(status=AccountStatus.REJECTED))
    assert client.post("/api/v1/me/resubmit", headers=h).status_code == 200
    r = client.post("/api/v1/me/resubmit", headers=h)
    assert r.status_code == 409 and code(r) == "INVALID_STATUS" and r.json()["error"]["current_status"] == "PENDING"


def test_br_ovam_03_what_each_status_may_do(client):
    """Pending: status screen only. Rejected: edit everything except email, resubmit. Approved: features."""
    pending = login(client, make_account(status=AccountStatus.PENDING))
    rejected = login(client, make_account(status=AccountStatus.REJECTED))
    assert client.get("/api/v1/me", headers=pending).status_code == 200
    assert code(client.get("/api/v1/_test/org-approved", headers=pending)) == "ACCOUNT_NOT_APPROVED"
    assert client.patch("/api/v1/me", headers=rejected, json={"name": "Corrected", "registration_number": "R-77"}).status_code == 200
    assert code(client.get("/api/v1/_test/org-approved", headers=rejected)) == "ACCOUNT_NOT_APPROVED"


# ---- feature gates -----------------------------------------------------------------------------------------


def test_ac_ovam_12_pending_and_rejected_refused_feature_endpoints(client):
    for status in (AccountStatus.PENDING, AccountStatus.REJECTED):
        h = login(client, make_account(status=status))
        r = client.get("/api/v1/_test/org-approved", headers=h)  # stand-in for offers/requests/browse (2.2, 2.4, 2.16)
        assert r.status_code == 403 and code(r) == "ACCOUNT_NOT_APPROVED"


def test_ac_ovam_48_bypassing_the_app_is_refused(client, admin):
    org = login(client, make_account())
    assert code(client.get("/api/v1/admin/accounts", headers=org)) == "FORBIDDEN"
    assert code(client.post(f"/api/v1/admin/accounts/{make_account(status=AccountStatus.PENDING).id}/approve", headers=org)) == "FORBIDDEN"
    pending = login(client, make_account(status=AccountStatus.PENDING))
    assert code(client.get(f"/api/v1/organizations/{make_account().id}", headers=pending)) == "ACCOUNT_NOT_APPROVED"
    rejected = login(client, make_account(status=AccountStatus.REJECTED))
    assert code(_cr(client, rejected, requested_name="Other")) == "ACCOUNT_NOT_APPROVED"
    assert code(client.patch("/api/v1/me", headers=admin, json={"phone": "0791112233"})) == "FORBIDDEN"


def test_ac_ovam_32_no_sub_user_management(app):
    paths = [getattr(r, "path", "") for r in app.routes]
    assert not [p for p in paths if any(w in p.lower() for w in ("member", "invite", "sub-user", "subuser", "/users", "team"))]


# ---- change requests (BR-OVAM-12) ------------------------------------------------------------------------------


def test_ac_ovam_33_change_request_pending_old_name_kept_one_at_a_time(client):
    h = login(client, make_account())
    r = _cr(client, h, requested_name="Al-Amal Foods")
    assert r.status_code == 201 and r.json()["change_request"]["status"] == "PENDING"
    me = _me(client, h)
    assert me["status"] == "APPROVED" and me["name"] == "Test Org" and me["pending_change_request"]["requested_name"] == "Al-Amal Foods"
    r = _cr(client, h, requested_name="Another")
    assert r.status_code == 409 and code(r) == "CHANGE_REQUEST_PENDING"
    assert client.delete("/api/v1/me/change-requests/current", headers=h).status_code == 204
    assert _cr(client, h, requested_name="Another").status_code == 201


def test_ac_ovam_34_number_needs_document_and_something_must_change(client):
    h = login(client, make_account(category=Category.CHARITY))
    r = _cr(client, h, requested_registration_number="CH-999")
    assert r.status_code == 400 and fields(r) == {("document", "DOCUMENT_REQUIRED")}
    r = _cr(client, h, requested_name="Test Org", requested_registration_number="REG-1")
    assert r.status_code == 400 and fields(r) == {("requested_name", "CHANGE_NOTHING_CHANGED")}
    assert _cr(client, h, PDF, requested_registration_number="CH-999").status_code == 201


def test_ac_ovam_35_admin_approves_or_rejects_change_request(client, admin, sent):
    acc = make_account(category=Category.CHARITY)
    h = login(client, acc)
    cr = _cr(client, h, PDF, requested_name="Hope Society", requested_registration_number="CH-2").json()["change_request"]
    with new_session() as s:
        old_doc = s.get(Account, acc.id).document_file_id
    r = client.post(f"/api/v1/admin/change-requests/{cr['id']}/approve", headers=admin)
    assert r.status_code == 200 and r.json()["change_request"]["status"] == "APPROVED"
    me = _me(client, h)
    assert (me["name"], me["registration_number"]) == ("Hope Society", "CH-2")
    with new_session() as s:
        assert s.get(Account, acc.id).document_file_id != old_doc
    assert sent.events(acc.id) == ([], ["CHANGE_REQUEST_APPROVED"])  # in-app + push, no email

    cr2 = _cr(client, h, requested_name="Hope Society Jordan").json()["change_request"]
    r = client.post(f"/api/v1/admin/change-requests/{cr2['id']}/reject", headers=admin, json={"reason": "  "})
    assert r.status_code == 400 and fields(r) == {("reason", "REASON_REQUIRED")}
    r = client.post(f"/api/v1/admin/change-requests/{cr2['id']}/reject", headers=admin, json={"reason": "No proof"})
    assert r.status_code == 200 and r.json()["change_request"]["reason"] == "No proof"
    assert _me(client, h)["name"] == "Hope Society"
    assert sent.notices[-1][1:] == ("CHANGE_REQUEST_REJECTED", {"reason": "No proof", "requested": {"name": "Hope Society Jordan"}})


def test_ac_ovam_36_cancel_and_approve_at_the_same_moment(app, admin):
    for _ in range(3):
        acc = make_account()
        c0 = TestClient(app, raise_server_exceptions=False)
        h = login(c0, acc)
        cr = _cr(c0, h, requested_name=f"Name {acc.id.hex[:5]}").json()["change_request"]
        barrier, results = threading.Barrier(2), {}

        def org() -> None:
            c = TestClient(app, raise_server_exceptions=False)
            barrier.wait()
            results["org"] = c.delete("/api/v1/me/change-requests/current", headers=h)

        def adm() -> None:
            c = TestClient(app, raise_server_exceptions=False)
            barrier.wait()
            results["admin"] = c.post(f"/api/v1/admin/change-requests/{cr['id']}/approve", headers=admin)

        threads = [threading.Thread(target=org), threading.Thread(target=adm)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        ok = [k for k, r in results.items() if r.status_code < 300]
        loser = results["admin" if ok == ["org"] else "org"]
        assert len(ok) == 1 and loser.status_code == 409 and code(loser) == "INVALID_STATUS"
        with new_session() as s:
            status = s.get(ProfileChangeRequest, cr["id"]).status
        assert status == ("CANCELLED" if ok == ["org"] else "APPROVED")


def test_br_ovam_12_independent_volunteer_has_no_change_requests(client):
    h = login(client, make_account(category=Category.INDEPENDENT_VOLUNTEER))
    assert code(_cr(client, h, requested_name="Other")) == "FORBIDDEN"
    r = client.patch("/api/v1/me", headers=h, json={"name": "Saved at once"})  # AC-OVAM-22
    assert r.status_code == 200 and r.json()["account"]["name"] == "Saved at once"


def test_br_ovam_12_admin_lists_pending_oldest_first(client, admin, fixed_clock):
    ids = []
    for n in range(2):
        h = login(client, make_account())
        ids.append(_cr(client, h, requested_name=f"Name {n}").json()["change_request"]["id"])
        fixed_clock.advance(minutes=1)
    items = client.get("/api/v1/admin/change-requests?status=PENDING", headers=admin).json()["items"]
    assert [i["id"] for i in items] == ids
    detail = client.get(f"/api/v1/admin/change-requests/{ids[0]}", headers=admin).json()["change_request"]
    assert detail["requested_name"] == "Name 0"


# ---- public profile (BR-OVAM-06) -------------------------------------------------------------------------------


def test_ac_ovam_23_public_profile_hides_contact_data(client):
    b = make_account(category=Category.CHARITY)
    hb = login(client, b)
    client.patch("/api/v1/me", headers=hb, json={"description": "We serve 300 families"})
    _logo(client, hb, PNG)
    ha = login(client, make_account())
    r = client.get(f"/api/v1/organizations/{b.id}", headers=ha)
    org = r.json()["organization"]
    assert r.status_code == 200
    assert set(org) == {"id", "name", "org_type", "kind", "description", "logo_url", "tags", "rating"}
    # 2.15 replaced the 2.1 stub: Verified is shown for every Approved account (FR-OQST-03, CR-044).
    assert org["description"] == "We serve 300 families" and [t["code"] for t in org["tags"]] == ["VERIFIED"] and org["rating"] is None
    assert client.get(org["logo_url"], headers=ha).content == PNG
    set_status(b.id, AccountStatus.SUSPENDED)
    assert client.get(f"/api/v1/organizations/{b.id}", headers=ha).status_code == 404
    assert client.get(f"/api/v1/organizations/{b.id}/logo", headers=ha).status_code == 404


def test_br_ovam_06_hidden_statuses_not_found(client):
    ha = login(client, make_account())
    for status in (AccountStatus.PENDING, AccountStatus.REJECTED, AccountStatus.DEACTIVATED):
        assert client.get(f"/api/v1/organizations/{make_account(status=status).id}", headers=ha).status_code == 404
    admin_id = make_account(role=Role.ADMIN).id
    assert client.get(f"/api/v1/organizations/{admin_id}", headers=ha).status_code == 404


def test_fr_bia_03_admin_may_save_language(client, admin):
    assert client.put("/api/v1/me/language", headers=admin, json={"preferred_language": "AR"}).status_code == 204
    with new_session() as s:
        assert s.execute(select(Account.preferred_language).where(Account.role == "ADMIN")).scalar_one() == "AR"


def test_ac_ovam_13_org_type_checked_on_type_specific_endpoints(client):
    """Part: the real offer/request endpoints are 2.2/2.4; the GR-02 type check runs on a Donator-only stand-in."""
    receiver = login(client, make_account(category=Category.CHARITY))
    donator = login(client, make_account(category=Category.BUSINESS))
    r = client.get("/api/v1/_test/donator-only", headers=receiver)
    assert r.status_code == 403 and code(r) == "FORBIDDEN"
    assert client.get("/api/v1/_test/donator-only", headers=donator).status_code == 200
