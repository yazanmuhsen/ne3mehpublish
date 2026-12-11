# Ne3meh — Android app (front end)

Flutter front end for Ne3meh. **No backend is connected yet.**
Every button already calls a placeholder function, so connecting the
server means filling in those functions — the screens don't need to change.

## Run it

```
flutter pub get
flutter run
```

On the log-in screen, use **Demo account** to enter as Charity, Business,
University, Administrator or a new account.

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

## How to connect the backend

1. Each `modules/<module>/<module>_api.dart` lists the calls that module
   makes. Every method has a comment with the **endpoint** (from the
   System Design, base path `/api/v1`) and the **requirement IDs**.
2. Every method goes through `Backend.request(...)` in
   `lib/core/backend.dart`. Right now it only prints the call and returns
   sample data. Replace its body with a real HTTP call (add the `http` or
   `dio` package, auth token, error mapping).
3. Search the project for `TODO(backend)` to find every button that calls
   a placeholder (plus a few notes where sample data or fake timers are used,
   e.g. the 3‑second "other side answered" timers in matching and donations).
4. Screens still show sample text (`[Name]`, `[Address]`…). Replace with
   data from the matching GET endpoints.

Example:

```dart
// modules/matching/matching_api.dart
/// POST /matches/{id}/accept · FR-AIDM-06/07
static Future<MatchState> accept(String id) =>
    Backend.request('POST', '/matches/$id/accept', sample: MatchState.waiting);
```
