# Ne3meh — the app (front end)

The team's Flutter front end, connected to the FastAPI backend.

## Two builds, one code base

| Build | How | What it does |
|---|---|---|
| **Demo** (default) | `flutter run` | No server. Every screen shows its sample data. **Demo account** on the log-in screen enters as Charity, Business, University, Administrator or a new account. |
| **Live** | `flutter run --dart-define=LIVE=true` | Real calls to the backend at `API_BASE_URL` (default `http://localhost:8000/api/v1`; on the Android emulator use `http://10.0.2.2:8000/api/v1`). The address can be changed on the log-in screen ("Server"). |

Development only: `--dart-define=SEED_PASSWORD=Ne3meh-dev-2026` shows the seeded accounts
(`python -m app.seed` and `python -m app.demo_seed` in `backend/`) as one-tap choices on the log-in screen.

In a browser the backend must allow the page's address: `CORS_ORIGINS=http://localhost:8080` in `backend/.env`.

## Tests

```
flutter analyze --no-fatal-infos
flutter test                                        # demo build: every screen, EN + AR, 360 dp, 200% text; connection layer
flutter test --dart-define=LIVE=true test_live      # live build: log in and saved session
```

## Folder layout (one folder per module)

```
lib/
  main.dart                  app start, language, theme
  shells.dart                bottom tabs for each role
  core/
    backend.dart             ← the ONE placeholder every call goes through
    theme.dart               colours, fonts
    widgets.dart             shared buttons, cards, fields
  modules/
    accounts/       2.1 OVAM, 2.12 BIA   accounts_api.dart + screens
    offers/         2.2 DCM, 2.3 AIDIE   offers_api.dart + screens
    requests/       2.4 CNM              requests_api.dart + screens
    matching/       2.5 AIDM             matching_api.dart + screens
    donations/      2.6 DCC, 2.7 THC, 2.9 DHT — also the Requests tab (charity) and Offers tab (business): 1 Posted · 2 Matched · 3 Accepted · 4 Done
    notifications/  2.8 NA
    impact/         2.10 ITR
    admin/          2.11 AM (+ admin parts of 2.1, 2.5, 2.13–2.15); admin_tools.dart = under review, monitoring, factors, tags, all matches, action log
    reviews/        2.13 ORR
    volunteering/   2.16 USVR
    home/           home screens (2.14 ORA featured spots, 2.15 tags shown)
```

## How the backend is connected

1. Each `modules/<module>/<module>_api.dart` lists the calls of that module, with the
   **endpoint** (see `docs/contracts/`, base path `/api/v1`) and the **requirement IDs**.
2. Every call goes through `lib/core/backend.dart`. In the demo build `Backend.request`
   returns the `sample` value; in the live build it sends the call and `parse` reads the answer.
   Errors come back as `ApiError` (code + field codes) and are shown through
   `lib/core/messages.dart` in the app language.
3. A screen that takes an `id` loads real data in the live build (`LiveLoad` in
   `lib/core/live_widgets.dart`: loading, error with retry, and loading again after a change).
   Without an id, or in the demo build, it shows the sample data.
4. The administrator's live screens are in `modules/admin/admin_live.dart`.
