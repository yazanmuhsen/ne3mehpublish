# Ne3meh

Bilingual (Arabic/English) mobile app: approved businesses donate surplus food and goods to approved charities, and charities publish volunteer opportunities.

- `backend/` — FastAPI + PostgreSQL API (`/api/v1`) and a worker process (jobs + scheduler)
- `mobile/` — Flutter app (talks only to the backend)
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

```powershell
cd mobile
flutter pub get
flutter gen-l10n
flutter test
```

Run on the Android emulator against the local backend (default `API_BASE_URL` is `http://10.0.2.2:8000/api/v1`):

```powershell
flutter run
```

On a physical phone, start the backend with `--host 0.0.0.0` and pass your PC's LAN address:
`flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000/api/v1`.
Without a backend: `flutter run --dart-define=USE_MOCK=true`.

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

Sample data inside the browser, no backend (this is what the shared demo link runs):

```powershell
cd mobile
flutter build web --release --dart-define=USE_MOCK=true --no-web-resources-cdn --pwa-strategy=none
```

Against your local backend: set `CORS_ORIGINS=http://localhost:8080` in `backend/.env`, then
`flutter run -d chrome --web-port 8080 --dart-define=API_BASE_URL=http://localhost:8000/api/v1`.
`CORS_ORIGINS` is empty by default: the phone app does not need it.

### Integration checks

- `uv run pytest tests/e2e` (in `backend/`): the end-to-end flows, the permission and error-format sweep over every endpoint, the notification sweep and the demo data.
- `flutter test test/integration_rtl_all_screens_test.dart` (in `mobile/`): every screen in Arabic at 360 dp and 200% text.
- `scripts/live_checks.sh` (bash): the app's API layer of all 15 modules against a running backend and worker, on an empty seeded database.

## Development accounts

`uv run python -m app.seed` (in `backend/`) creates one administrator, one Approved organization per category and one Pending organization. The emails and the shared development password are in [backend/app/seed.py](backend/app/seed.py); mock mode uses the same accounts.

## Machine requirements

Docker Desktop and the Android emulator both need CPU virtualization turned on in the BIOS/UEFI (Intel VT-x or AMD SVM Mode) and WSL 2.

Android builds need the Android SDK command-line tools, NDK 28.2.13676358 and a system image for the emulator. Install them from Android Studio (SDK Manager / Device Manager) or with `sdkmanager`. A Pixel 7 device on Android 16 (API 36, Google APIs x86_64) is the one tested.
