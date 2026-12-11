# Audit progress

If you are picking this up after a break: read this file, then `BUGS.md`, `RISKS.md` and `QUESTIONS.md`.

Branch: `audit/full-review` (from `main` at `2bdf724`). Never push to `main`, never deploy, never touch the demo (`site/`, `scripts/build_site.sh`, branch `gh-pages`).

## Doing now

**All seven phases are complete (11 December 2026).** Nothing is in progress. If you say "continue", the next useful work is whatever you decide in `QUESTIONS.md` (Q-1 to Q-14); the two open bugs (BUG-012, BUG-013) wait for those decisions.

## Phases

### Phase 1: Discovery — done
- [x] Read the requirement document, CLAUDE.md, README, contracts index, traceability
- [x] `PROJECT_MAP.md` (endpoints and tables generated from the code)
- [x] System runs locally (PostgreSQL 16, migrations, seed, API, worker, connected web build of the app)
- [x] Baseline: backend 620 tests pass; app 259 + 8 pass; first app 252 pass; no known vulnerable packages; code check clean on bug and security rules
- [~] System Design (docx): only the parts the requirement document points to were used (error codes, engineering decisions quoted in the code). Not read cover to cover. Reason: the requirement document is the authority and time went to testing.

### Phase 2: Requirements — done
- [x] `REQUIREMENTS.md`: 208 IDs extracted by `audit/tools/trace.py`
- [x] Vague, contradictory and missing requirements listed (top of `REQUIREMENTS.md`)
- [x] Code without a requirement, requirements without code (same place)

### Phase 3: Test design — done
- [x] `TEST_PLAN.md`: categories, manual checks, what could not be tested, traceability matrix
- [x] Every one of the 208 IDs has a test or a stated reason (165 pass by ID, 25 pass under a narrower ID, 7 removed or measured by hand, 11 not testable here)
- [x] One command: `scripts/test_all.sh`, documented in `README.md`

### Phase 4: Execute and fix — done
- [x] 13 bugs logged in `BUGS.md`: 11 fixed (failing test first, then the fix, one commit each except BUG-002/003/004 together), 2 open with reasons (BUG-012 low, BUG-013 medium, a design decision)
- [x] Code-check and dependency-audit findings reviewed (nothing real left)

### Phase 5: Risks — done (`RISKS.md`, 52 entries)
- [x] Security  - [x] Reliability/operations  - [x] Code/architecture  - [x] Legal/compliance
- [x] Business  - [x] UX/accessibility  - [x] Project/team

### Phase 6: Mitigation — done
- [x] Code fixes (the bug fixes; local database port closed to the network)
- [x] Draft privacy notice, terms, consent and cookies note, licence review (`audit/legal/`, all marked DRAFT)
- [x] Backup script and restore test (`audit/ops/`); restore test run on the local development database: passed (migration 0017, 11 accounts, 25 offers, 7 requests, 25 matches restored into a scratch database, then dropped)
- [x] Deployment and monitoring guide (`audit/ops/DEPLOYMENT.md`)
- [x] "Needs our decision" items have a recommendation and an entry in `QUESTIONS.md`

### Phase 7: Final — done
- [x] Final runs: backend 642 passed; app 267 passed; app connected mode 13 passed; first app 252 passed; server code check clean; app code check 0 errors, 0 warnings, 32 notes; no known vulnerable packages
- [x] Read-only check of the live main URL: **not possible, no live URL exists** (assumption A3)
- [x] `git diff origin/main..audit/full-review -- site scripts/build_site.sh` is empty; `gh-pages` still at `4adc3ac`, never pushed to
- [x] `FINAL_REPORT.md`
- [x] Second pass over `PROGRESS.md`, `BUGS.md`, `RISKS.md` after the first "done": corrected one cross-reference, the severity counts and the top-10 order

## Definition of done, checked

| Item | State |
|---|---|
| Every phase ticked or blocked with a reason | Yes (one partial item in Phase 1, with the reason) |
| Every requirement has a test or a reason | Yes |
| All tests pass or failures are logged | All pass |
| No Critical or High left without a fix | None was Critical; both High are fixed |
| Every risk category examined | Yes, seven |
| Demo untouched | Yes, shown by the diff |
| Final report written | Yes |
