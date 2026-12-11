# Ne3meh

Bilingual (Arabic/English) mobile app: approved businesses donate surplus food and goods to approved charities, and charities publish volunteer opportunities.

- `backend/` — FastAPI + PostgreSQL API (`/api/v1`) and a worker process (jobs + scheduler)
- `mobile/` — Flutter app: the team's front end (from `salmaNe3meh`), connected to the backend. Details in [mobile/README.md](mobile/README.md)
- `mobile_legacy/` — the first app, kept for its tests of the API layer
- `docs/specs/` — the requirements (authority: `Ne3meh_Developer_Requirements.md`)
- `docs/contracts/` — API contract per module · `docs/plan/` — briefs, questions, traceability

Rules for contributors and for Claude Code: [CLAUDE.md](CLAUDE.md).

## Prerequisites

- Docker Desktop (for PostgreSQL), or PostgreSQL 16 installed locally
- [uv](https://docs.astral.sh/uv/) (installs Python 3.12 and the backend dependencies)
- Flutter stable (from STEP C)

## Backend

```powershell
docker compose up -d db
cd backend
copy .env.example .env
uv sync
uv run alembic upgrade head
uv run uvicorn app.main:app --reload
```

Check: <http://localhost:8000/api/v1/health> → `{"status":"ok","database":"ok"}`

Worker (job dispatcher + scheduler), in a second terminal:

```powershell
cd backend
uv run python -m app.worker
```

Tests (use the `ne3meh_test` database that compose creates):

```powershell
cd backend
uv run pytest
```

If you created the compose volume before `ne3meh_test` existed, create it once:
`docker compose exec db psql -U ne3meh -c "CREATE DATABASE ne3meh_test"`.

## Mobile

The app has two builds from the same code:

- **Demo** (default): no server. Every screen shows the sample data it was designed with; **Demo account** on the log-in screen enters as any role.
- **Live** (`--dart-define=LIVE=true`): talks to the backend.

```powershell
cd mobile
flutter pub get
flutter test
flutter test --dart-define=LIVE=true test_live
flutter run                                        # demo
flutter run --dart-define=LIVE=true --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1   # Android emulator + local backend
```

On a physical phone, start the backend with `--host 0.0.0.0` and pass your PC's LAN address as `API_BASE_URL`.
The address can also be changed on the log-in screen ("Server").
Add `--dart-define=SEED_PASSWORD=Ne3meh-dev-2026` in development to get the seeded accounts as one-tap choices on the log-in screen.

## Demo kit

Demo data (a realistic Arabic/English story: offers, requests, proposals, an agreed donation with chat, a completed one with reviews, one Under Review, Drafts read from a description, volunteer opportunities, a featured organization). Every record is made through the API, so it follows every rule and has its logs:

```powershell
cd backend
uv run alembic upgrade head
uv run python -m app.seed
uv run python -m app.demo_seed
```

Run the backend and the worker with `AI_PROVIDER=demo` in `backend/.env` to get scripted AI answers without an API key (development only). The demo walk-through is in [docs/demo/demo-script.md](docs/demo/demo-script.md).

### The app in a browser

Demo (what the shared demo link runs):

```powershell
cd mobile
flutter build web --release --no-web-resources-cdn --pwa-strategy=none
```

Live, against your local backend: set `CORS_ORIGINS=http://localhost:8080` in `backend/.env`, then
`flutter run -d chrome --web-port 8080 --dart-define=LIVE=true --dart-define=SEED_PASSWORD=Ne3meh-dev-2026`.
`CORS_ORIGINS` is empty by default: the phone app does not need it.

### The published links

`scripts/build_site.sh` builds the GitHub Pages site into `_site/` (pages in `site/`); its contents go to the `gh-pages` branch.

- <https://yazanmuhsen.github.io/ne3mehpublish/demo/> — the demo build: sample data, no server.
- <https://yazanmuhsen.github.io/ne3mehpublish/app/> — the live build. There is no hosted backend: it talks to the backend on the viewer's own computer (`http://localhost:8000/api/v1`, changeable on the log-in screen), which must run with `CORS_ORIGINS=https://yazanmuhsen.github.io`.

### Integration checks

- `uv run pytest tests/e2e` (in `backend/`): the end-to-end flows, the permission and error-format sweep over every endpoint, the notification sweep and the demo data.
- `flutter test` (in `mobile/`): every screen of the team's app on sample data in English and Arabic, at 360 dp and at 200% text, plus the connection layer.
- `flutter test` (in `mobile_legacy/`): the first app's tests.
- `scripts/live_checks.sh` (bash): the API layer of all 15 modules (the `mobile_legacy` one) against a running backend and worker, on an empty seeded database.

## Development accounts

`uv run python -m app.seed` (in `backend/`) creates one administrator, one Approved organization per category and one Pending organization. The emails and the shared development password are in [backend/app/seed.py](backend/app/seed.py); mock mode uses the same accounts.

## Machine requirements

Docker Desktop and the Android emulator both need CPU virtualization turned on in the BIOS/UEFI (Intel VT-x or AMD SVM Mode) and WSL 2.

Android builds need the Android SDK command-line tools, NDK 28.2.13676358 and a system image for the emulator. Install them from Android Studio (SDK Manager / Device Manager) or with `sdkmanager`. A Pixel 7 device on Android 16 (API 36, Google APIs x86_64) is the one tested.

## Run every check with one command

```bash
scripts/test_all.sh
```

Runs the backend tests, the code checks, the dependency vulnerability check, the app tests in both modes and the first app's tests, then rebuilds the requirement-to-test table in `audit/TEST_PLAN.md`. Needs the database from `docker compose up -d db`, `uv` and Flutter. The audit of December 2026 (what was tested, the bugs fixed, the open risks and what the team still has to decide) is in `audit/FINAL_REPORT.md`.
