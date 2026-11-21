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

## Development accounts

`uv run python -m app.seed` (in `backend/`) creates one administrator, one Approved organization per category and one Pending organization. The emails and the shared development password are in [backend/app/seed.py](backend/app/seed.py); mock mode uses the same accounts.

## Machine requirements

Docker Desktop and the Android emulator both need CPU virtualization turned on in the BIOS/UEFI (Intel VT-x or AMD SVM Mode) and WSL 2.

Android builds need the Android SDK command-line tools, NDK 28.2.13676358 and a system image for the emulator. Install them from Android Studio (SDK Manager / Device Manager) or with `sdkmanager`. A Pixel 7 device on Android 16 (API 36, Google APIs x86_64) is the one tested.
