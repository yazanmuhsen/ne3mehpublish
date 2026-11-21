# PR — Foundation (module 0) · branch `module/0-foundation`

Shared backend core, auth base, Flutter shell (2.12 BIA) and CI. Brief: [0-foundation.md](0-foundation.md) · Contract: [docs/contracts/foundation.md](../../contracts/foundation.md) · Trace: [traceability.md](../traceability.md).

## Built
- **Backend core:**
  - errors (GR-04)
  - clock (GR-05, test override)
  - unit of work + lock order (GR-06)
  - conditional updates and version checks (GR-08)
  - audit status logs + AdminActionLog, append-only by trigger (GR-10)
  - settings: two typed tables seeded with every Part I §6 default, ranges as CHECKs
  - jobs/outbox + worker + APScheduler, one leader via an advisory lock (GR-07)
  - AI interface + StubAi (NFR-REL-05)
  - file uploads (GR-12)
  - JSON logs with request id
- **Auth base:**
  - account, account_status_log, auth_session
  - login and logout, with opaque tokens stored as SHA-256
  - 30-min sliding idle expiry
  - Suspended/Deactivated refused, and their sessions ended (AC-OVAM-38)
  - GR-02 dependencies
  - `GET /me`, `PUT /me/language`
  - dev seed (`python -m app.seed`)
- **Flutter shell:**
  - Riverpod, go_router, dio with GR-04 error parsing, secure token storage
  - ARB catalogues in Arabic and English, error code → message map
  - RTL/LTR following the app language, digit normalizer, localized dates
  - welcome (with language switch), login, status screen, home per role, settings from every screen
  - Mock and API repositories behind a one-line switch (`--dart-define=USE_MOCK=true`)
- **CI:**
  - backend job: alembic upgrade on an empty DB + pytest
  - mobile job: flutter analyze + flutter test

## Postponed (with reason)
| ID | Reason |
|---|---|
| GR-09 | No time-based entity yet; the first is 2.2 |
| GR-15 | No email until 2.1 |
| FR-OVAM-04 (lockout, password reset), SD ED-13 (rate limit) | Belong to 2.1 |
| FR-BIA-04 (notification language) | 2.8 |
| NFR-SEC-02 HTTPS | Deployment |
| NFR-PERF-*, REL-01..03, SCAL-* | Measured or built at deployment |

## Stubs
- Added: `core/ai/stub.py` (StubAi).
- Removed: none (no earlier modules).

## Tests
- **Backend:** 119 pytest tests on real PostgreSQL 16, all passing, also on the `docker compose` database with the default `.env`. Races use two connections (conditional update, SKIP LOCKED); time rules move the core clock.
- **Mobile:** 38 Flutter tests against MockRepository, all passing; `flutter analyze` clean.
- **CI (GitHub Actions):** green on `module/0-foundation`: the backend job (alembic upgrade on an empty DB + pytest) and the mobile job (flutter analyze + flutter test).
- **Live check (web):** the web build of the same app, run against the real backend, logged in as the seeded admin, pending and donator accounts, flipped Arabic RTL ↔ English LTR, and returned to login with the localized message when the account was suspended mid-session.
- **Live check (Android):** on the Android 16 emulator (Pixel 7, API 36), the debug build ran against the backend on the `docker compose` database. The seeded admin landed on the English Administrator home and the seeded charity on the Arabic RTL charity home; the welcome language switch flipped the layout.

## Open questions
None. Q-04 (the field codes) was answered from `openapi.yaml` plus one team decision (`INVALID_FORMAT`). Q-10 (a JSON body over 64 KB) is 400 `VALIDATION_ERROR`, and the limit is built.

## Not yet verified
- iOS: needs a Mac with Xcode.
- A physical phone (only the emulator so far).
