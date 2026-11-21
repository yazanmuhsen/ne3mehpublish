# Module 0 — Foundation (brief)

Branch: `module/0-foundation` · Status: brief approved 2026-11-21 (incl. Q-08, Q-09) · STEPs A–D built 2026-11-21 (user approved running B–D without stopping) · PR text: [0-foundation-pr.md](0-foundation-pr.md)
Sources read:
- **DR:** CLAUDE.md; Developer Requirements v2.0 (2026-11-09) Part I, Part III and §2.12 BIA. Also §2.1 (login/status rules), §2.3 and §2.5 (AI interface) and §2.8 (device tokens), where the foundation touches them.
- **SD:** System Design v1.2 (2026-11-15), used where DR is silent: §1.4, §3.1 ED-01..22, §6, §10, §12.3, §13. Q-08 asks whether it becomes an official source.
- **FRS:** FR-BIA-03.2, for intent.

Not supplied: the Module 2.1–2.5 files, Project Decisions & Standards, and SD's `schema.sql` / `openapi.yaml`.

**Error codes the foundation uses** (DR + SD §10.3), with HTTP status:
- **400:** `VALIDATION_ERROR`
- **401:** `UNAUTHENTICATED`, `SESSION_EXPIRED`, `INVALID_CREDENTIALS`
- **403:** `FORBIDDEN`, `ACCOUNT_NOT_APPROVED`, `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED`
- **404:** `NOT_FOUND`
- **409:** `INVALID_STATUS` (+ `current_status`), `<ENTITY>_CHANGED` (+ `current_version`)
- **413:** `FILE_TOO_LARGE`
- **415:** `FILE_TYPE_NOT_ALLOWED`
- **500:** `SERVER_ERROR`
- **503:** `SERVICE_UNAVAILABLE`

The values of `fields[].code` are still open (Q-04).

## 1. Purpose

Not a business module. It builds the shared code every module relies on, so modules 2.1–2.16 only add their own rules:
- **Backend core:** errors, clock, database and transactions, audit, settings, jobs and worker, AI interface with a stub, file uploads, permissions.
- **Auth base:** a minimal Account, plus login, logout and idle expiry.
- **Flutter shell:** the 2.12 BIA screens (bilingual, RTL/LTR, digits), welcome, login, the status screen and home placeholders.
- **CI** for both.

Module 2.1 (OVAM) later extends Account and adds registration, approval, lockout, password reset and the status-change actions.

## 2. Requirement IDs

### Part I — global rules
| ID | Decision | Where / reason |
|---|---|---|
| GR-01 | BUILD | `status_gate` dependency; login refuses Suspended/Deactivated; Pending/Rejected → `ACCOUNT_NOT_APPROVED` on feature endpoints; status screen in app |
| GR-02 | BUILD | `core/permissions` dependencies in fixed order |
| GR-03 | BUILD | status read from DB on every request (no status in token); `reload_account_for_update()` helper for transactions |
| GR-04 | BUILD | `/api/v1`, `AppError` → error JSON `{code, message, fields?, current_status?, current_version?}` (SD §10.3), validation → 400 `VALIDATION_ERROR` + `fields`, UUID/ISO-8601 serializers. JSON body ≤ 64 KB (SD §13.4). Field codes: Q-04 |
| GR-05 | BUILD | `core/clock` (UTC storage, Asia/Amman helpers, test override) |
| GR-06 | BUILD | `unit_of_work()` + `lock_in_order()` helper (account → offer → request → match → others by id) |
| GR-07 | BUILD | outbox/job rows written in the transaction; worker picks up after commit; retries |
| GR-08 | BUILD (helpers only) | `client_request_id` unique-per-owner mixin, `version` column mixin, `conditional_update()` helper, `<ENTITY>_CHANGED` raiser. Used by modules. |
| GR-09 | BUILD (helper only) | `effective_status()` pattern documented + clock-based helper; actual rules live in modules |
| GR-10 | BUILD | status-log mixin + `write_status_log()`; edit-change mixin; `AdminActionLog` table + writer; DB triggers block UPDATE/DELETE on log tables |
| GR-11 | BUILD | no delete paths in core except finished job rows; documented |
| GR-12 | BUILD | `core/files`: sniff type from bytes, 5 MB streaming limit, temp → final move after commit, previous file kept on failure; 413 `FILE_TOO_LARGE`, 415 `FILE_TYPE_NOT_ALLOWED` (SD ED-08, §13.4) |
| GR-13 | BUILD | `Page` schema + `paginate()` (20 per page, newest first default) |
| GR-14 | BUILD | `TrimmedStr`, `Reason` (non-blank, ≤ 500) Pydantic types |
| GR-15 | POSTPONE | no email is sent in the foundation; SMTP sender comes with 2.1 (account events, reset) |
| GR-16 | BUILD (part) | AI interface takes only the §2.3/§2.5 fields; masking BR-AIDIE-04 → 2.3; admin thread visibility → 2.6 |
| P1–P6 | n/a | Business principles, applied by the business modules. The foundation adds nothing against them. |
| §5 shared lists | POSTPONE | categories/units/quantity/location/window validators → first users 2.2/2.4 (will live in `core/shared`). Only the 4 account categories (§2) are needed now. |
| §6 settings | BUILD | all defaults seeded (list in §6 below); read-only accessor; editing → 2.5 (PFR-AIDM-04) / 2.11 |
| §7 entities | BUILD (part) | Account (minimal), AccountStatusLog, AdminActionLog; all others → their modules |

### Accounts / auth (from §2.1, only what the foundation needs)
| ID | Decision | Note |
|---|---|---|
| PFR-OVAM-01.3 | BUILD (part) | email unique case-insensitive (unique index on `lower(email)`); "reserved forever" holds because accounts are never deleted |
| PFR-OVAM-01.2/.4 | BUILD (part) | admins only via seed/CLI, never via API |
| FR-OVAM-04 | BUILD (part) | login, logout, 30-min sliding idle expiry (401 `SESSION_EXPIRED`), routing by role and status, Suspended/Deactivated refused at login and on next request with 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` + session ended. **POSTPONE to 2.1:** lockout (AC-OVAM-16, 423 `ACCOUNT_LOCKED`), password reset, rate limit on public endpoints (SD ED-13, 429 `RATE_LIMITED`), ending sessions on status change |
| FR-OVAM-01..03, 05, 06, BR-OVAM-02/04 | POSTPONE | 2.1. Seed writes `new → Pending/Approved` status logs directly. |
| AC-OVAM-38 | BUILD | suspended account's next request → `ACCOUNT_SUSPENDED`, app goes to login |

### 2.12 BIA
| ID | Decision | Note |
|---|---|---|
| FR-BIA-01 | BUILD | ARB catalogues (ar/en) keyed by message codes, incl. every error code |
| FR-BIA-02 | BUILD | RTL/LTR from app language; directional padding; mirrored icons |
| FR-BIA-03 | BUILD | switch on welcome + settings sheet reachable from every screen. Before login: device choice, stored on device. At login: the **account's** saved language is applied and stored on device (FRS FR-BIA-03.2, Q-07). Logged in: a change goes to `PUT /me/language` and the device |
| FR-BIA-04 | POSTPONE (part) | account `language` stored now; notification language → 2.8; bilingual explanations → 2.5; user text shown as entered (no translation anywhere) |
| BR-BIA-01 | BUILD | Western digits in both languages; Eastern Arabic input normalized (input formatter + backend normalizer); localized month names via `intl` |

### Part III — NFRs
| ID | Decision | Note |
|---|---|---|
| NFR-SEC-01 | BUILD | argon2id password hashes (salted) |
| NFR-SEC-02 | POSTPONE | HTTPS is a deployment item (TLS at the host); dev runs HTTP on localhost |
| NFR-SEC-03 | BUILD | = GR-02 |
| NFR-SEC-04 | BUILD | 30-min idle expiry, read from settings (fixed) |
| NFR-SEC-05 | POSTPONE | lockout → 2.1 |
| NFR-SEC-06 | BUILD | = GR-12 |
| NFR-SEC-07 | BUILD | SQLAlchemy parameterized queries; Pydantic validation; opaque random tokens, SHA-256 hashed in DB; `Authorization: Bearer`; no cookies; flutter_secure_storage |
| NFR-PRIV-01, 04 | BUILD (part) | minimal Account fields; AI interface accepts only listed fields |
| NFR-USAB-03 | BUILD | error code → localized message map |
| NFR-USAB-04/05 | BUILD | shell screens checked at 360 dp, 200% text, contrast, semantics |
| NFR-REL-04 | BUILD | = GR-06 |
| NFR-REL-05 | BUILD | `StubAi`, provider by config (`AI_PROVIDER=stub`) |
| NFR-LOC-01..03 | BUILD | UTF-8, BR-BIA-01, bidi-safe text widgets |
| NFR-DATA-02/03 | BUILD | = GR-10 (append-only enforced by DB trigger) |
| NFR-DATA-01 | BUILD (part) | = GR-11 |
| NFR-MAIN-01 | BUILD | module folders per CLAUDE.md §5 |
| NFR-MAIN-02 | BUILD | = §6 settings |
| NFR-MAIN-03 | BUILD | structured error log with time, request id, path, account id |
| NFR-COMP-01/02 | BUILD | Android minSdk 29 (Android 10), iOS deployment target 16.0 |
| NFR-PERF-*, REL-01..03, SCAL-*, AIQ-*, USAB-01/02 | POSTPONE | measured or built with the modules / deployment |

## 3. Screens (Flutter, STEP C)
| Screen | Who | States |
|---|---|---|
| Welcome + language switch | everyone, logged out | data |
| Login | logged out | idle, submitting, error (per code) |
| Status screen (Pending / Rejected) | ORG not Approved | loading, data, error; logout button |
| Home placeholder — Administrator | ADMIN | loading, data, error |
| Home placeholder — Donator / Receiver / Volunteer Provider | ORG Approved, by org type | loading, data, error |
| Settings sheet (language, logout) | logged in, reachable from every screen | data |
Routing (go_router redirect):
- no token → welcome
- token + `GET /me` → ADMIN home, or ORG by status: Approved → the home for its org type; Pending/Rejected → status screen
- `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED`, `SESSION_EXPIRED` or `UNAUTHENTICATED` → clear token → login

## 4. Endpoints (proposed — contract in STEP 2)
| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/api/v1/health` | public | liveness + DB check |
| POST | `/api/v1/auth/login` | public | email + password → token + account summary incl. saved language |
| POST | `/api/v1/auth/logout` | authenticated | ends the session |
| GET | `/api/v1/me` | authenticated; passes the status gate for Pending/Rejected (SD §10.2) | role, status, org type, kind, name, language (drives routing). The full profile and rejection reason come with 2.1 (`PATCH /me` etc.) |
| PUT | `/api/v1/me/language` | authenticated; passes the status gate (SD §13.2 "own account, language") | save language to account (FR-BIA-03) |

Paths follow SD §9.1. There are no other business endpoints. A test-only router (only when `ENV=test`) exercises each GR-02 dependency.

## 5. Tables (Alembic migration 0001)
| Table | Key columns |
|---|---|
Names follow SD §6.1 (singular).
| Table | Key columns |
|---|---|
| `account` | id uuid, email (stored lowercase, CHECK + unique — SD §6.3), password_hash, role ORG/ADMIN, status PENDING_APPROVAL/APPROVED/REJECTED/SUSPENDED/DEACTIVATED, category BUSINESS/CHARITY/SCHOOL_UNIVERSITY/INDEPENDENT_VOLUNTEER, org_type DONATOR/RECEIVER/VOLUNTEER_PROVIDER, kind INSTITUTIONAL/INDEPENDENT, name, language ar/en, version, created_at, updated_at. CHECKs: category → type/kind (`account_category_type`); ADMIN rows have no category/type and are always APPROVED (`account_admin_shape`) |
| `account_status_log` | from, to, event, reason, actor_type, actor_id (CHECK: null ⇔ SYSTEM), created_at (append-only) |
| `auth_session` | id, account_id, token_hash (SHA-256, unique), created_at, last_seen_at, ended_at, end_reason (LOGOUT/IDLE/ACCOUNT_SUSPENDED/ACCOUNT_DEACTIVATED) |
| `platform_settings` | one typed row: every non-matching §6 value + version + updated_at (SD ED-10) |
| `matching_settings` | one typed row: weights, near/max distance, min overlap, min score, response window + version (SD ED-10; editing belongs to 2.5) |
| `platform_setting_log`, `matching_setting_log` | field, old_value, new_value, actor_id, created_at (append-only) |
| `admin_action_log` | id, admin_id, action, target_type, target_id, reason, created_at (append-only, D-27) |
| `job` | id, kind, payload jsonb, status PENDING/RUNNING/DONE/FAILED, attempts, run_after, worker_lease_until, last_error, created_at, finished_at — a generic table for foundation-level jobs; modules add their own job tables (SD ED-03) and reuse the same claim helper (SKIP LOCKED + lease, ED-07) |
| `stored_file` | id, owner_account_id, purpose, content_type, size_bytes, storage_key, created_at |

Append-only: a `forbid_update_delete()` trigger on every log table (SD §6.3). The application role gets only INSERT/SELECT on log tables; that's a deployment item, and the trigger is the guard in code.

## 6. Settings seeded (Part I §6 — values from the spec, never in code)
login_lockout_failures 5 (fixed) · login_lockout_minutes 15 (5–60) · session_idle_minutes 30 (fixed) · password_reset_validity_minutes 60 (15–1440) · match_weights {S30,Q20,L20,A15,U15} (whole, total 100) · near_distance_km 10 (1–100) · max_distance_km 50 (2–200, near < max) · min_handoff_overlap_minutes 30 (5–240) · min_match_score 50 (1–100) · proposal_response_hours 24 (1–168) · collection_reminder_hours [24, 2] (1–72 each) · second_confirmation_reminder_hours 24 / under_review_limit_hours 48 (1–168, limit > reminder) · no_confirmation_limit_hours 48 / no_arrangement_limit_days 7 (24 h–30 days) · under_review_highlight_days 5 (1–30) · kg_per_meal 0.5 (> 0) · top_contributors_n 10 (1–50) · ranking_weights {30,30,20,20} (total 100) · max_active_placements 5 (1–20) · tag criteria §2.15 (highly rated ≥ 4.5 avg & ≥ 5 reviews; premium ≥ 4.5 & ≥ 10 reviews & ≥ 20 completed; top contributor = top N of last completed quarter; reassessment monthly) · min_independent_participants 5 (fixed).
Not seeded (A-10): carbon/waste factors, average kg per piece/box. The allowed ranges become DB CHECK constraints plus a validator that 2.5 and 2.11 reuse for edits.

Where each value goes:
- **`matching_settings`:** match weights, near/max distance, minimum overlap, minimum score, proposal response window.
- **`platform_settings`:** all the rest. kg per meal stays here as DR §6 says. SD C-15 would move it to a versioned impact factor; that decision belongs to 2.10 (Q-09).
- **Fixed values** (lockout failures 5, idle 30 min, independent minimum 5): stored and read like the others, but no edit path may change them.

## 7. Background jobs
| Job | Schedule | Foundation behavior |
|---|---|---|
| Job dispatcher | poll every few seconds (worker) | claims `job` rows with `FOR UPDATE SKIP LOCKED` + lease, runs the registered handler, retries with backoff, marks DONE/FAILED |
| `noop_minutely` | every minute (APScheduler) | heartbeat only — proves the scheduler runs. One scheduler leader via a PostgreSQL advisory lock (SD §12.3) |
| Housekeeping (sessions, old job rows after 30 days) | daily | POSTPONE to 2.1/2.8 (SD §12.3), when there are reset tokens and device tokens to purge too |

## 8. Notifications
None sent by the foundation. The outbox is the transport 2.8 will use. Device-token registration at login (PFR-NA-01) → 2.8; the login response will leave room for it.

## 9. Internal functions exposed
`get_clock()`, `unit_of_work()`, `lock_in_order()`, `conditional_update()`, `write_status_log()`, `write_admin_action()`, `enqueue_job()` (inside caller's transaction), `get_setting()`, `ai.extract/same_type/explain`, `files.receive_upload()`, permission dependencies `authenticate`, `require_role`, `status_gate`, `require_org_type`, `owned_or_404`, `require_state`.

## 10. Stubs
- **Created:** `core/ai/stub.py` StubAi — `extract` → raises `AI_UNAVAILABLE`; `same_type` → every pair `FALLBACK` (S = 0.5); `explain` → returns "use template" so 2.5 renders its own template (template wording is defined by 2.5, not here).
- **To replace:** none (no earlier modules).
- 2.1 will extend `accounts` via its own migration; no stubs needed for that.

## 11. Tricky rules
- **GR-03 / AC-OVAM-38:** the token never carries status. On every request `authenticate` loads the account. If it is Suspended or Deactivated, it ends the session (`ended_at`, reason) in its own short transaction and returns the refusal code. The app then clears the token → login.
- **Idle expiry:** expired when `now - last_seen_at > session_idle_minutes`, using the core clock. Updating `last_seen_at` on every request is throttled to once a minute so each request doesn't cost a write. Expiry is still exact, because it compares against the stored time.
- **Pending/Rejected:** login succeeds (FR-OVAM-01: new accounts are logged in and shown "under review"). `status_gate` refuses feature endpoints with 403 `ACCOUNT_NOT_APPROVED`. The endpoints that opt out are `/me`, `/me/language` and logout now; resubmit and notifications join later (SD §10.2, §13.2).
- **Login enumeration:** unknown email and wrong password give the same `INVALID_CREDENTIALS`, with the same timing (dummy hash check).
- **Lock order:** `lock_in_order()` takes typed rows, sorts by (rank, id), and runs `SELECT … FOR UPDATE` in that order, so no deadlocks between modules.
- **Outbox:** job rows are inserted in the business transaction; the worker never sees uncommitted rows. Handlers must be idempotent (retries).
- **Files:** stream to a temp file, counting bytes, and abort past 5 MB. Sniff magic bytes (PDF `%PDF`, PNG, JPEG), never the client header.
  - *As built (store-then-commit):* the bytes move to a fresh unique key **before** commit, and the `stored_file` row is inserted in the same transaction. Nothing references the key until the commit, and a rollback deletes the bytes.
  - *Why this differs from SD ED-08's "promote after commit":* a committed row can never point at missing bytes. ED-08 is an engineering choice (label C), so changing it touches no requirement.
  - On any failure the temp file is deleted and the old reference is kept.
- **Append-only logs:** PostgreSQL trigger raises on UPDATE/DELETE of log tables (tested).
- **Test clock:** `FixedClock` injected through a FastAPI dependency override and a worker setting — only in tests.

## 12. Seed (dev)
`python -m app.seed`, idempotent:
- 1 ADMIN
- 4 Approved ORG accounts, one per category: Business/Donator, Charity/Receiver, School-University/VP Institutional, Independent Volunteer/VP Independent
- 1 Pending ORG

Dev-only passwords live in `backend/.env.example` / seed file; status logs are written as SYSTEM.

## 13. Open questions (also in docs/plan/questions.md)
Answered from the supplied files: Q-01, Q-02, Q-03, Q-05, Q-06, Q-07, and part of Q-04.

Still open:
- **Q-04** (`fields[].code` values): doesn't block STEP A. Validation errors return `VALIDATION_ERROR` with each field's name, and the field codes stay TODO constants until `openapi.yaml` is supplied.
- **Q-08:** add SD and FRS to CLAUDE.md §2 as sources?
- **Q-09:** settings table shape and where kg per meal lives.
