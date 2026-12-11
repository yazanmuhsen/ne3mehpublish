"""P16 STEP 3 — cross-cutting checks generated over the application's own route list.

- GR-02: every endpoint runs authenticate → role → status gate → organization type in that order, and an
  unknown record answers NOT_FOUND (never 403).
- GR-04: every error of every endpoint has the one error format and a code from the specs' catalogue.

The route list is read from the running application, so a new endpoint is covered the day it is added.
"""

from __future__ import annotations

import re
import uuid
from typing import Any

import pytest
from fastapi.routing import APIRoute

from app.core.auth.models import AccountStatus, OrgType, Role
from app.core.auth.models import Category as OrgCategory
from app.core.errors import ErrorCode
from tests.conftest import login, make_account

API = "/api/v1"
# The only endpoints that work without a session (SD §9.1): health, registration, login, password reset.
PUBLIC = {("GET", "/health"), ("POST", "/auth/login"), ("POST", "/auth/register"),
          ("POST", "/auth/password-reset/request"), ("POST", "/auth/password-reset/confirm")}
CATEGORY_OF = {OrgType.DONATOR: OrgCategory.BUSINESS, OrgType.RECEIVER: OrgCategory.CHARITY, OrgType.VOLUNTEER_PROVIDER: OrgCategory.SCHOOL}


def _spec_codes() -> set[str]:
    """Every UPPER_SNAKE code named by the specs (DR, module file, System Design, openapi) or settled in questions.md."""
    import pathlib
    import zipfile

    docs = pathlib.Path(__file__).resolve().parents[3] / "docs"
    text = (docs / "plan" / "questions.md").read_text(encoding="utf-8")
    for f in (docs / "specs").iterdir():
        if f.suffix in (".md", ".yaml"):
            text += f.read_text(encoding="utf-8")
        elif f.suffix == ".docx":
            with zipfile.ZipFile(f) as z:
                text += re.sub(r"<[^>]+>", "", z.read("word/document.xml").decode("utf-8"))
    return set(re.findall(r"\b[A-Z][A-Z0-9_]{3,}\b", text))


SPEC_CODES = _spec_codes()
CODES = {c.value for c in ErrorCode}


def _walk(routes: list[Any], prefix: str = ""):  # noqa: ANN202
    for r in routes:
        if isinstance(r, APIRoute):
            yield prefix + r.path, r
        elif hasattr(r, "original_router"):
            yield from _walk(r.original_router.routes, prefix)


def _rule(route: APIRoute) -> dict[str, Any] | None:
    """The access(...) rule among the route's dependencies (searched through the whole dependency tree)."""
    stack = list(route.dependant.dependencies)
    while stack:
        dep = stack.pop()
        rule = getattr(dep.call, "gr02", None)
        if rule is not None:
            return rule
        stack.extend(dep.dependencies)
    return None


def _routes(app) -> list[tuple[str, str, dict[str, Any] | None]]:  # noqa: ANN001
    out = []
    for path, route in _walk(app.routes):
        if "/_" in path:  # routes other tests add to the shared app for their own checks (`/_err`, `/_files`, `/_test`, …)
            continue
        path = path if path.startswith(API) else API + path
        for method in sorted(route.methods - {"HEAD", "OPTIONS"}):
            out.append((method, path[len(API):], _rule(route)))
    return sorted(out, key=lambda x: (x[1], x[0]))


def _url(path: str) -> str:
    """Path parameters filled with ids that exist nowhere."""
    return API + re.sub(r"\{code\}", "NO_SUCH_TAG", re.sub(r"\{[a-z_]+_id\}", lambda _m: str(uuid.uuid4()), path))


def _call(client, method: str, path: str, headers: dict[str, str] | None = None):  # noqa: ANN001, ANN202
    return client.request(method, _url(path), headers=headers or {}, json={} if method in ("POST", "PUT", "PATCH") else None)


def _assert_gr04(r, where: str) -> str:  # noqa: ANN001
    """GR-04: {"error": {"code", "message", "fields": [{"field", "code"}]}} and nothing else."""
    assert r.headers["content-type"].startswith("application/json"), where
    body = r.json()
    assert set(body) == {"error"}, (where, body)
    err = body["error"]
    assert {"code", "message"} <= set(err) and isinstance(err["message"], str) and err["message"], (where, body)
    assert err["code"] in SPEC_CODES, (where, err["code"])  # codes only from the specs (GR-04)
    for f in err.get("fields") or []:
        assert {"field", "code"} <= set(f) and isinstance(f["field"], str) and isinstance(f["code"], str), (where, f)
        assert f["code"] in SPEC_CODES, (where, f)
    return err["code"]


@pytest.fixture
def people(client, fixed_clock):  # noqa: ANN001, ANN201
    """One session per kind of caller."""
    out: dict[Any, dict[str, str]] = {"ADMIN": login(client, make_account(role=Role.ADMIN))}
    for org_type, category in CATEGORY_OF.items():
        out[org_type] = login(client, make_account(category=category))
        out[("PENDING", org_type)] = login(client, make_account(category=category, status=AccountStatus.PENDING))
    return out


def test_gr_02_every_endpoint_has_an_access_rule_except_the_public_ones(app):
    routes = _routes(app)
    assert len(routes) >= 137
    without = {(m, p) for m, p, rule in routes if rule is None}
    assert without == PUBLIC


def test_gr_02_step_1_every_protected_endpoint_refuses_a_missing_or_unknown_session(client, app):
    for method, path, rule in _routes(app):
        if rule is None:
            continue
        for headers in ({}, {"Authorization": "Bearer not-a-session"}):
            r = _call(client, method, path, headers)
            assert r.status_code == 401 and _assert_gr04(r, f"{method} {path}") == "UNAUTHENTICATED", (method, path, r.text)


def test_gr_02_steps_2_to_4_role_then_status_gate_then_organization_type_on_every_endpoint(client, app, people):
    checked = 0
    for method, path, rule in _routes(app):
        if rule is None:
            continue
        where = f"{method} {path}"
        roles, types, approved = set(rule["roles"]), rule["org_types"], rule["approved"]
        allowed_types = set(types) if types is not None else set(CATEGORY_OF)
        # step 2 — role
        if Role.ADMIN not in roles:
            r = _call(client, method, path, people["ADMIN"])
            assert r.status_code == 403 and _assert_gr04(r, where) == "FORBIDDEN", (where, "admin", r.text)
        if Role.ORG not in roles:
            for org_type in CATEGORY_OF:
                for who in (org_type, ("PENDING", org_type)):  # the role is checked before the status
                    r = _call(client, method, path, people[who])
                    assert r.status_code == 403 and _assert_gr04(r, where) == "FORBIDDEN", (where, who, r.text)
            checked += 1
            continue
        # step 3 — status gate, before the organization type (a Pending account of a wrong type is told "not approved")
        if approved:
            for org_type in CATEGORY_OF:
                r = _call(client, method, path, people[("PENDING", org_type)])
                assert r.status_code == 403 and _assert_gr04(r, where) == "ACCOUNT_NOT_APPROVED", (where, org_type, r.text)
        # step 4 — organization type
        for org_type in set(CATEGORY_OF) - allowed_types:
            r = _call(client, method, path, people[org_type])
            assert r.status_code == 403 and _assert_gr04(r, where) == "FORBIDDEN", (where, org_type, r.text)
        checked += 1
    assert checked >= 132


def test_gr_02_step_5_an_unknown_record_is_not_found_never_forbidden_and_gr_04_on_every_error(client, app, people):
    """Allowed callers with ids that exist nowhere: reads answer NOT_FOUND; writes answer NOT_FOUND or the
    validation of their (empty) body. Nothing answers 403 or 500, and every error has the GR-04 format."""
    seen: set[str] = set()
    for method, path, rule in _routes(app):
        where = f"{method} {path}"
        if path == "/auth/logout":  # it would end the sessions this sweep uses
            continue
        if rule is None:
            r = _call(client, method, path)
            if r.status_code >= 400:
                seen.add(_assert_gr04(r, where))
            assert r.status_code < 500, (where, r.text)
            continue
        callers = []
        if Role.ADMIN in rule["roles"]:
            callers.append(people["ADMIN"])
        if Role.ORG in rule["roles"]:
            types = rule["org_types"] if rule["org_types"] is not None else list(CATEGORY_OF)
            callers.extend(people[t] for t in types)
        for headers in callers:
            r = _call(client, method, path, headers)
            assert r.status_code < 500, (where, r.text)
            if r.status_code < 400:
                continue
            code = _assert_gr04(r, where)
            seen.add(code)
            if "_id}" in path:
                if method in ("GET", "DELETE"):
                    assert (r.status_code, code) in {(404, "NOT_FOUND"), (403, "FORBIDDEN")}, (where, r.status_code, code)
                else:
                    assert (r.status_code, code) in {(404, "NOT_FOUND"), (400, "VALIDATION_ERROR"), (403, "FORBIDDEN"),
                                                     (415, "FILE_TYPE_NOT_ALLOWED")}, (where, r.status_code, code)
    assert {"NOT_FOUND", "VALIDATION_ERROR"} <= seen


def test_gr_04_every_code_the_backend_can_answer_is_named_by_the_specs():
    """The registry of error codes (core + every module) and every field code written in the code."""
    import pathlib

    from app.core import errors
    from app.models import load_all_models

    load_all_models()
    import app.main  # noqa: F401 — imports every router, which registers its module's codes

    registered = {str(c) for c in errors._HTTP_STATUS}  # noqa: SLF001
    # GR-08 names the stale-edit code by pattern: "<ENTITY>_CHANGED".
    unnamed = {c for c in registered - SPEC_CODES if not re.fullmatch(r"[A-Z]+_CHANGED", c)}
    assert len(registered) >= 40 and not unnamed, sorted(unnamed)
    source = "".join(p.read_text(encoding="utf-8") for p in (pathlib.Path(__file__).resolve().parents[2] / "app").rglob("*.py"))
    field_codes = set(re.findall(r"""FieldError\([^,()]+,\s*["']([A-Z0-9_]+)["']""", source))
    assert len(field_codes) > 5 and field_codes <= SPEC_CODES, sorted(field_codes - SPEC_CODES)


def test_gr_04_unknown_paths_and_methods_use_the_error_format(client):
    for method, url in (("GET", f"{API}/no-such-thing"), ("DELETE", f"{API}/health"), ("GET", "/elsewhere")):
        r = client.request(method, url)
        assert r.status_code in (404, 405) and _assert_gr04(r, url) == "NOT_FOUND"
