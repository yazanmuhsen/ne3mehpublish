# Audit progress

If you are picking this up after a break: read this file, then `BUGS.md`, `RISKS.md` and `QUESTIONS.md`, and continue at "Doing now".

Branch: `audit/full-review` (from `main` at `2bdf724`). Never push to `main`, never deploy, never touch the demo (`site/`, branch `gh-pages`).

## Doing now

Phase 4/5: security and behaviour review of the backend core, then the app.

## Phases

### Phase 1: Discovery
- [x] Read the requirement document, CLAUDE.md, README, contracts index, traceability
- [x] `PROJECT_MAP.md` (endpoints and tables generated from the code)
- [x] System runs locally (PostgreSQL 16, migrations, seed, API, worker, live web build of the app)
- [x] Baseline: backend 620 tests pass; app 259 + 8 pass; old app 252 pass; `pip-audit` no known vulnerabilities; `ruff` (bug and security rules) nothing real in `app/`
- [ ] Read System Design (docx) security and operations sections

### Phase 2: Requirements
- [x] `REQUIREMENTS.md`: 208 IDs extracted by `audit/tools/trace.py`
- [ ] Vague / contradictory / missing requirements listed
- [ ] Code without a requirement, requirements without code

### Phase 3: Test design
- [x] Traceability table generated (ID → tests)
- [ ] Tests for the 49 IDs that no test names (or a reason why not)
- [ ] `TEST_PLAN.md` written (happy, negative, boundary, role, state, integration, security, responsive, accessibility, performance)

### Phase 4: Execute and fix
- [ ] Bugs logged in `BUGS.md`, each with a failing test first, then the fix, then the full suite

### Phase 5: Risks
- [ ] Security  - [ ] Reliability/operations  - [ ] Code/architecture  - [ ] Legal/compliance
- [ ] Business  - [ ] UX/accessibility  - [ ] Project/team

### Phase 6: Mitigation
- [ ] Code fixes  - [ ] Draft Privacy Policy and Terms (`audit/legal/`)  - [ ] Backup and restore script  - [ ] Deployment and monitoring guide

### Phase 7: Final
- [ ] Full suites, linter, dependency audit one last time
- [ ] `git diff` shows the demo untouched
- [ ] `FINAL_REPORT.md`
