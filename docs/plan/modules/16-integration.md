# Integration phase (P16) and verification of P0–P15

Done in the copy repository `ne3mehpublish`, branch `claude/project-thread-yq239r`, on top of the full module stack (migrations 0001–0017). The approval after each step was delegated by the project owner for this phase; each step was treated as approved once its checks passed.

## Result in one table

| Check | Result |
|---|---|
| Backend tests (`uv run pytest`) | 619 passed, 0 failed, 0 skipped |
| Database migrations on an empty database | pass |
| App tests (`flutter test`) | 252 passed, 0 failed |
| App static analysis (`flutter analyze`) | no issues |
| App API layer against the running backend + worker (15 live checks, one per module) | 15 passed |
| Web build against the real backend with demo data, every reachable screen, Arabic and English | 87 screens per language, 0 problems |
| Published browser demo (sample data), every screen, 7 accounts, Arabic and English | 92 screens per language, 0 problems |

## Part 1. Verification of the module prompts P0–P15

What was checked for every module:

1. Its brief, contract, PR description and traceability section exist.
2. Every AC- and BR- ID of the Developer Requirements has at least one test with the ID in its name (script over the specs and the test folders: 172 requirement IDs, none without coverage except the ones listed in traceability, "IDs with no automated proof").
3. Its backend tests pass and its migration applies on an empty database.
4. Its Flutter screens have loading, empty, error and data states and pass their widget tests.
5. Its ApiRepository works against the real backend (live check).
6. No stub marker is left behind (see STEP 1).

| Prompt | Module | Verdict | Notes |
|---|---|---|---|
| P0 | Foundation (+ 2.12 BIA) | done | BIA has no branch of its own; it is built in the foundation and in 2.8 |
| P1 | 2.1 OVAM | done | all AC-OVAM-01..48 have tests |
| P2 | 2.8 NA | done | phone push itself waits for Firebase (Q-17); in-app centre and outbox tested |
| P3 | 2.2 DCM | done | same-day offers allowed (Q-20, migration 0017) |
| P4 | 2.4 CNM | done | layout overflow in Arabic at 200% text fixed here (see findings) |
| P5 | 2.3 AIDIE | done | one bug fixed (finding 1); accuracy run waits for an API key (Q-25) |
| P6 | 2.5 AIDM | done | same-type accuracy run waits for an API key (Q-25) |
| P7 | 2.6 DCC | done | |
| P8 | 2.7 THC | done | |
| P9 | 2.9 DHT | done | |
| P10 | 2.10 ITR | done | |
| P11 | 2.13 ORR | done | REVIEW_RESTORED is never raised (Q-28) |
| P12 | 2.14 ORA | done | |
| P13 | 2.15 OQST | done | |
| P14 | 2.16 USVR | done | |
| P15 | 2.11 AM | done | |

## Part 2. P16 step by step

### STEP 1. Stub sweep
- No `# STUB:` marker is left in `backend/app`.
- Every `stubs.py` that remains only forwards to the real module (kept so the import paths of earlier modules did not change).
- In the app every feature picks MockRepository only when built with `USE_MOCK=true`; the default is ApiRepository.
- The AI has three providers chosen by `AI_PROVIDER`: `stub` (default, "AI is down" behaviour), `anthropic` (real, needs a key), `demo` (scripted answers for demos and live checks, added in this phase, refused in production by the demo seed).

### STEP 2. End-to-end tests
`backend/tests/e2e/test_flows.py`, eight flows a to h (names in traceability). They use the HTTP API only and run the real worker code between steps. After every flow a check confirms that each status of each record is explained by its log rows (GR-10).

### STEP 3. Cross-cutting checks
- GR-02 on all 137 endpoints, generated from the route table: no token, wrong role, Pending/Suspended account, wrong organization type, unknown record (NOT_FOUND, never 403).
- GR-04: every error body has the agreed shape and uses only codes found in the specs.
- Notifications: every event code is raised by some action (except REVIEW_RESTORED), is stored, and has Arabic and English text.
- Arabic pass: every screen of the router at 360 dp and 200% text, right to left, no overflow.
- Live checks: all 15 modules, app API layer against the running backend and worker.
- Browser pass of the web build against the real backend in both languages.

### STEP 4. Traceability
`docs/plan/traceability.md` now has an integration section, rows for the 12 IDs that had none, the removed IDs, and an honest list of IDs with no automated proof.

### STEP 5. Demo kit
- `python -m app.demo_seed`: demo data made through the API (tested by `tests/e2e/test_demo_seed.py`).
- `docs/demo/demo-script.md`: two phones plus administrator.
- README: demo kit, browser build, integration checks.
- Browser demo: https://yazanmuhsen.github.io/ne3mehpublish/ (sample data in the browser, built from this branch, served from the `gh-pages` branch).

## Findings and fixes

| # | Found by | Problem | Fix |
|---|---|---|---|
| 1 | live check (aidie) | Saving a Draft whose availability end is before its start answered 500 SERVER_ERROR | now a field error (`availability_end`, VALUE_OUT_OF_RANGE) with a regression test |
| 2 | Arabic pass | Several list rows overflowed at 360 dp with 200% text (status chips in offers, requests, review queue, history, administrator lists, tag buttons) | trailing content limited and scaled (`TileTrailing`), chips moved under the title where needed |
| 3 | Arabic pass | The error banner's Retry button pushed the message out of view at 200% text | button moved under the message |
| 4 | Arabic pass | Request detail summary row and urgency badge overflowed | flexible columns, wrapping |
| 5 | live check | The aidie live check had fixed dates that had passed | dates made relative to today |
| 6 | browser pass | The web build downloaded fonts at run time | Roboto, Noto Sans Arabic and a small symbols font are bundled |
| 7 | browser pass | A browser client on another origin could not call the API | optional `CORS_ORIGINS` setting, off by default, tested |

No test was weakened, skipped or deleted. No spec file was edited.

## What is still open (needs the team, not code)

- **Q-25 Anthropic API key.** The real AI provider is written and tested against recorded answers. It has never run against the real service. The accuracy runs (NFR-AIQ-01/03) and AI timing (NFR-PERF-03) wait for the key.
- **Q-17 Firebase files and Apple account.** Phone push is not delivered; no iOS build exists. In-app notifications work.
- **Hosting.** The backend runs on a developer machine. There is no public server, so the shared link shows sample data, not live data. HTTPS, backups, availability and load numbers (NFR-SEC-02, NFR-REL-01..03, NFR-PERF-01/02, NFR-SCAL) depend on this.
- **Real devices.** The app was tested by widget tests and in Chromium. It has not been run on a physical Android or iOS phone in this phase, and no TalkBack/VoiceOver pass was done.

## PR description

- **Built:** P16 STEP 1–5 as above. IDs touched: GR-02, GR-04, GR-10, FR-BIA-02, NFR-USAB-04/05, NFR-REL-05, FR-AIDIE-06 (finding 1).
- **Postponed:** the IDs in traceability "IDs with no automated proof", each with its reason.
- **Stubs added/removed:** none added; none left. `DemoAi` is a provider, not a stub.
- **Open questions:** Q-17, Q-25.
