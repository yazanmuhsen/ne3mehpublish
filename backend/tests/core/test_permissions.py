"""GR-02 check order: one generic test per dependency, plus the order between them."""

from __future__ import annotations

import uuid

from app.core.auth.models import AccountStatus, Category, Role
from app.core.db import unit_of_work
from app.core.files import StoredFile
from tests.conftest import login, make_account


def _code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def _file(owner_id: uuid.UUID, purpose: str = "OPEN") -> uuid.UUID:
    with unit_of_work() as uow:
        f = StoredFile(owner_account_id=owner_id, purpose=purpose, content_type="image/png", size_bytes=1,
                       sha256="0" * 64, storage_key=f"t/{uuid.uuid4().hex}")
        uow.session.add(f)
        uow.session.flush()
        return f.id


# ---- step 1: authenticate -----------------------------------------------------------------------------

def test_gr_02_authenticate_missing_token_unauthenticated(client):
    r = client.get("/api/v1/_test/org-approved")
    assert r.status_code == 401 and _code(r) == "UNAUTHENTICATED"


def test_gr_02_authenticate_unknown_token_unauthenticated(client):
    r = client.get("/api/v1/_test/org-approved", headers={"Authorization": "Bearer not-a-real-token"})
    assert r.status_code == 401 and _code(r) == "UNAUTHENTICATED"


def test_gr_02_authenticate_wrong_scheme_unauthenticated(client):
    acc = make_account()
    token = login(client, acc)["Authorization"].split(" ", 1)[1]
    r = client.get("/api/v1/_test/org-approved", headers={"Authorization": f"Basic {token}"})
    assert r.status_code == 401 and _code(r) == "UNAUTHENTICATED"


# ---- step 2: role ---------------------------------------------------------------------------------------

def test_gr_02_role_org_on_admin_endpoint_forbidden(client):
    h = login(client, make_account())
    r = client.get("/api/v1/_test/admin-only", headers=h)
    assert r.status_code == 403 and _code(r) == "FORBIDDEN"


def test_gr_02_role_admin_on_org_endpoint_forbidden(client):
    h = login(client, make_account(role=Role.ADMIN))
    r = client.get("/api/v1/_test/org-approved", headers=h)
    assert r.status_code == 403 and _code(r) == "FORBIDDEN"


def test_gr_02_role_admin_on_admin_endpoint_ok(client):
    h = login(client, make_account(role=Role.ADMIN))
    assert client.get("/api/v1/_test/admin-only", headers=h).status_code == 200


# ---- step 3: status gate (GR-01) -------------------------------------------------------------------------

def test_gr_01_pending_account_not_approved(client):
    h = login(client, make_account(status=AccountStatus.PENDING_APPROVAL))
    r = client.get("/api/v1/_test/org-approved", headers=h)
    assert r.status_code == 403 and _code(r) == "ACCOUNT_NOT_APPROVED"


def test_gr_01_rejected_account_not_approved(client):
    h = login(client, make_account(status=AccountStatus.REJECTED))
    r = client.get("/api/v1/_test/org-approved", headers=h)
    assert r.status_code == 403 and _code(r) == "ACCOUNT_NOT_APPROVED"


def test_gr_01_approved_account_passes(client):
    h = login(client, make_account())
    assert client.get("/api/v1/_test/org-approved", headers=h).json() == {"ok": "APPROVED"}


# ---- step 4: organization type ---------------------------------------------------------------------------

def test_gr_02_org_type_receiver_on_donator_endpoint_forbidden(client):
    h = login(client, make_account(category=Category.CHARITY))
    r = client.get("/api/v1/_test/donator-only", headers=h)
    assert r.status_code == 403 and _code(r) == "FORBIDDEN"


def test_gr_02_org_type_donator_passes(client):
    h = login(client, make_account(category=Category.BUSINESS))
    assert client.get("/api/v1/_test/donator-only", headers=h).json() == {"ok": "DONATOR"}


# ---- order between steps ----------------------------------------------------------------------------------

def test_gr_02_order_role_before_status_gate(client):
    """A Pending organization calling an admin endpoint fails at the role step, not the status gate."""
    h = login(client, make_account(status=AccountStatus.PENDING_APPROVAL))
    assert _code(client.get("/api/v1/_test/admin-only", headers=h)) == "FORBIDDEN"


def test_gr_02_order_status_gate_before_org_type(client):
    """A Pending charity calling a Donator endpoint fails at the status gate, not the type step."""
    h = login(client, make_account(category=Category.CHARITY, status=AccountStatus.PENDING_APPROVAL))
    assert _code(client.get("/api/v1/_test/donator-only", headers=h)) == "ACCOUNT_NOT_APPROVED"


# ---- step 5: ownership -> NOT_FOUND, never 403 --------------------------------------------------------------

def test_gr_02_ownership_other_org_gets_not_found(client):
    owner, other = make_account(), make_account()
    file_id = _file(owner.id)
    r = client.get(f"/api/v1/_test/files/{file_id}", headers=login(client, other))
    assert r.status_code == 404 and _code(r) == "NOT_FOUND"


def test_gr_02_ownership_missing_record_same_answer(client):
    r = client.get(f"/api/v1/_test/files/{uuid.uuid4()}", headers=login(client, make_account()))
    assert r.status_code == 404 and _code(r) == "NOT_FOUND"


def test_gr_02_ownership_owner_and_admin_read(client):
    owner = make_account()
    file_id = _file(owner.id)
    assert client.get(f"/api/v1/_test/files/{file_id}", headers=login(client, owner)).status_code == 200
    admin = make_account(role=Role.ADMIN)
    assert client.get(f"/api/v1/_test/files/{file_id}", headers=login(client, admin)).status_code == 200


# ---- step 6: target state ---------------------------------------------------------------------------------

def test_gr_02_state_invalid_status_with_current_status(client):
    owner = make_account()
    file_id = _file(owner.id, purpose="LOCKED")
    r = client.post(f"/api/v1/_test/files/{file_id}/act", headers=login(client, owner))
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "INVALID_STATUS" and r.json()["error"]["current_status"] == "LOCKED"


def test_gr_02_order_ownership_before_state(client):
    """Someone else's record in a 'wrong' state still answers NOT_FOUND — existence is not revealed."""
    owner, other = make_account(), make_account()
    file_id = _file(owner.id, purpose="LOCKED")
    assert _code(client.post(f"/api/v1/_test/files/{file_id}/act", headers=login(client, other))) == "NOT_FOUND"


def test_gr_02_state_allowed_passes(client):
    owner = make_account()
    file_id = _file(owner.id, purpose="OPEN")
    assert client.post(f"/api/v1/_test/files/{file_id}/act", headers=login(client, owner)).json() == {"ok": "acted"}
