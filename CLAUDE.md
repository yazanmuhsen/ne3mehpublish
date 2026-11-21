# CLAUDE.md — Ne3meh

## 1. Project
Ne3meh is a bilingual (Arabic/English) mobile app. Approved businesses (Donators) donate surplus food and goods to approved charities (Receivers). Charities also publish volunteer opportunities that Volunteer Providers apply to.
Components: Flutter app → FastAPI backend → PostgreSQL. The AI service is called ONLY by the backend. The app never talks to the AI or the database.
Team: Yazan (backend lead), Zain (AI + backend), Salma (Flutter + backend). Third-year students building a professional-quality project.

## 2. Sources of truth (in this order)
1. docs/specs/Ne3meh_Developer_Requirements.md — the authority for every rule, number, status, field, error code and permission.
2. docs/specs/Ne3meh_Module_2.x_*.md (modules 2.1–2.5) and Ne3meh_Project_Decisions_and_Standards.md — use ONLY where (1) is silent. If they disagree with (1), (1) wins.
3. docs/specs/Ne3meh_System_Design.docx (v1.2) and its companion docs/specs/openapi.yaml (v1.1) — error codes, field codes, HTTP statuses, table names, endpoint paths, engineering decisions ED-01..ED-22. Use ONLY where (1) and (2) are silent.
4. docs/specs/Ne3meh_FRS_detailed.docx — original FRS, for intent only; superseded wherever (1) changed it.
5. docs/contracts/<code>.md — the agreed API contract of a module. Code must match it.
6. docs/plan/ — module briefs, questions.md, traceability.md.
Part I of the Developer Requirements (P1–P6, GR-01..GR-16, §5 shared lists, §6 settings, §7 entities) applies to EVERY module.

## 3. Hard rules
- NEVER invent behavior, numbers, roles, statuses, fields, error codes or endpoints the specs do not support.
- Missing or unclear → STOP, add one short question with the requirement IDs to docs/plan/questions.md, and ask the user. Do not guess.
- Technical names (tables, paths, classes) may be chosen freely. Behavior may not.
- One module at a time, following the Module Build Procedure (§12). Stop after every step and wait for approval.
- Do not edit other modules' code except stubs and integration points the step names.
- Never edit spec files. Never weaken, skip or delete a test to make it pass.
- Every requirement ID of the module ends up BUILT or POSTPONED (with reason) in the module brief and PR description.

## 4. Stack
- Backend: Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2, Alembic, PostgreSQL, pytest.
- Background work: job/outbox rows in the database + one worker process with a scheduler (APScheduler).
- Push: Firebase Cloud Messaging. Email: SMTP, only for account events and password reset (GR-15).
- Mobile: Flutter (stable), Riverpod, go_router, dio, flutter_localizations + ARB files, flutter_secure_storage.
- CI: GitHub Actions — backend: pytest + alembic upgrade on empty DB; mobile: flutter analyze + flutter test.

## 5. Repo layout
backend/app/core/            config, db + transactions, auth, permissions (GR-02), errors (GR-04), audit (GR-10), clock (GR-05), settings, jobs/outbox, files (GR-12), ai/ (interface + stub + provider)
backend/app/modules/<code>/  router.py, service.py, models.py, schemas.py, jobs.py, stubs.py
backend/alembic/             one migration per change; never edit an applied migration
backend/tests/<code>/        test names include AC-/BR- IDs, e.g. test_ac_dcm_22_edit_cancels_open_proposals
mobile/lib/core/             theme, router, api client, error-code → message map, l10n, digit normalizer
mobile/lib/features/<code>/  data/ (repository interface, mock_repository, api_repository, models), providers/, screens/, widgets/
mobile/lib/l10n/             app_ar.arb, app_en.arb
docs/contracts/<code>.md     API contract per module
docs/plan/modules/<id>-<code>.md  module brief
Module codes: ovam 2.1, dcm 2.2, aidie 2.3, cnm 2.4, aidm 2.5, dcc 2.6, thc 2.7, na 2.8, dht 2.9, itr 2.10, am 2.11, bia 2.12, orr 2.13, ora 2.14, oqst 2.15, usvr 2.16.

## 6. Backend rules (Part I — everywhere)
- GR-04 API: base /api/v1, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps, dates YYYY-MM-DD, times HH:MM. Errors: {"error":{"code","message","fields":[{"field","code"}]}}. Codes only from the specs.
- GR-02 check order on EVERY endpoint, as reusable FastAPI dependencies: authenticate → role → status gate (GR-01) → organization type (FORBIDDEN) → ownership/involvement (NOT_FOUND, never 403) → target state (INVALID_STATUS + current_status).
- GR-03 account status read at query time and re-read inside every state-changing transaction. Never copied.
- GR-06 multi-record changes commit fully or not at all. Lock order: account → offer → request → match → other rows by ascending id (SELECT … FOR UPDATE).
- GR-07 notifications, matching runs and AI calls start only after commit: write job/outbox rows inside the transaction; the worker processes them. Failures retry and never undo the change.
- GR-08 creates carry client_request_id (repeat returns the existing record); edits carry expected_version (stale → <ENTITY>_CHANGED); status changes are conditional updates so exactly one competing action wins; no-op edits change nothing.
- GR-09 time-based outcomes apply on every read and action immediately ("effective status"); scheduled jobs only record them and notify.
- GR-05 store UTC; calendar logic in Asia/Amman; always the core clock service (tests control it), never the device clock.
- GR-10 every status change logged (from, to, event, reason, actor_type ADMIN/ORGANIZATION/SYSTEM, actor_id, time); edit records keep old and new values; every administrator write also writes one AdminActionLog row; logs append-only.
- GR-11 never delete business records or logs (only Drafts, discarded extractions, device tokens, finished job rows).
- GR-12 files: type from content, size checked while receiving, documents PDF/JPG/PNG, images JPG/PNG, ≤ 5 MB, visible only after stored and committed; failure keeps the previous file.
- GR-13 lists: 20 per page, newest first unless stated. GR-14 user text never translated, trimmed, required reasons not blank, ≤ 500 chars unless stated.
- GR-16 nothing identifying sent to the AI; admins see all records, message threads only with an open report or Under Review.
- Quantities: NUMERIC (exact decimals), never floats; rules in Part I §5. API sends quantities as decimal strings.
- Settings: read from a settings table seeded with Part I §6 defaults; never hard-code those values.
- Internal cross-module functions (P1–P9, I2–I4, confirmDraft, TR1–TR9 triggers) run inside the caller's transaction and return who to notify after commit.
- A stub lives in the caller module's stubs.py, has the real signature, and is marked `# STUB: replaced by module 2.x`.

## 7. AI rules
- Only the backend calls the AI, through app/core/ai with three calls: extract (2.3), same_type (2.5), explain (2.5).
- Send only what §2.3 and §2.5 list; mask emails and phone-like numbers first (BR-AIDIE-04).
- Validate every answer; invalid/missing/ambiguous → empty field or fallback (S = 0.5 FALLBACK, template explanation). Never guess.
- The AI never decides (P5): the backend computes every score and rule; people confirm.
- A stub implementation must exist so everything works without the AI (NFR-REL-05). The provider is chosen by configuration.

## 8. Flutter rules
- Each feature: repository interface + MockRepository + ApiRepository; a Riverpod provider selects one (one-line switch).
- Every screen handles loading, empty, error and data states.
- All text from ARB (Arabic + English); no hard-coded strings; backend error codes → localized messages.
- RTL for Arabic, LTR for English, from the app language; use directional (start/end) padding and alignment, never left/right; mirror direction-dependent icons.
- Western digits 0–9 shown in both languages; Eastern Arabic input normalized (BR-BIA-01); localized month names.
- The app only hides buttons; the backend is the authority (GR-02).
- Min width 360 dp; text size up to 200%; contrast ≥ 4.5:1; semantic labels for screen readers (NFR-USAB-04/05).

## 9. Testing
- Each AC-/BR- row gets at least one test with the ID in its name.
- Real PostgreSQL test database. Race cases use two connections at the same moment.
- Time rules are tested by moving the core clock, never by sleeping.
- Flutter widget tests run against MockRepository.

## 10. Commands
Backend: docker compose up -d db · cd backend · alembic upgrade head · uvicorn app.main:app --reload · pytest
Worker:  cd backend · python -m app.worker
Mobile:  cd mobile · flutter pub get · flutter gen-l10n · flutter run · flutter analyze · flutter test

## 11. Git
main protected · branches module/<id>-<code> or task/<name> · small commits "dcm: edit cancels open proposals (FR-DCM-04)" · one PR per module/task, CI green, one reviewer who did not write it · PR description: IDs built, IDs postponed (reason), stubs added/removed, open questions.

## 12. Module Build Procedure (every module prompt follows this)
Each step ends with a short summary of what changed and the words "STEP N DONE — waiting for approval". Do not start the next step until the user approves.
STEP 1 — Brief. Read Part I and the module's spec section (+ older module file if listed). Write docs/plan/modules/<id>-<code>.md with: purpose; every requirement ID (FR/PFR/BR/AC/NFR) marked BUILD or POSTPONE+reason; screens per role; endpoints (proposed); tables; background jobs and schedule; notifications (event codes from §2.8); internal functions used/exposed; stubs to create and stubs to replace; tricky rules (transactions, locks, races, effective status); questions. Add questions to docs/plan/questions.md.
STEP 2 — Contract. Write docs/contracts/<code>.md: for each endpoint method, path, role, GR-02 checks, request and response JSON examples, error codes (spec only), pagination. No code yet.
STEP 3 — Screens (Flutter, mock data). Models, repository interface, MockRepository with realistic AR/EN data, providers, screens with all states, ARB strings, RTL check. Widget tests.
STEP 4 — Backend. Alembic migration, models, schemas, service logic, routes per contract, GR-02 dependencies, audit logs, stubs. Run the app and the migration.
STEP 5 — Background, notifications, AI. Jobs/scheduled processes, outbox events, AI calls (stub first). Skip with "not applicable" if the module has none.
STEP 6 — Tests. One test per AC-/BR- row plus the race/time/failure cases the spec names; full test suite green. List any ID without a test and why.
STEP 7 — Connect and integrate. Switch Flutter to ApiRepository, replace the stubs this module owns in earlier modules, run the integration check with merged modules, update docs/plan/traceability.md (ID → file → test), and write the PR description.
STEPS 3 and 4 may run in parallel in separate Claude Code sessions once STEP 2 is approved.
