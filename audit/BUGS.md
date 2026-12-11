# Bug log

Severity: **Critical** (data loss, security hole, crash) · **High** (core feature broken) · **Medium** (partly broken / bad UX) · **Low** (cosmetic).
Each bug has a test that shows it, the root cause, and the commit that fixed it.
"Role" is the hat that found it (QA, Security, Senior Engineer, DevOps, UX).

| ID | Severity | Role | Summary | Status | Fix commit |
|---|---|---|---|---|---|
| BUG-001 | High | QA | A password reset could be requested but never finished in the app | Fixed (deep link still to do, see RISKS R-48) | `37f682f` |
| BUG-002 | Medium | Security | No protective browser headers on any answer | Fixed | `998e9fe` |
| BUG-003 | Low | Security | Interactive API documentation public in production | Fixed | `998e9fe` |
| BUG-004 | Medium | DevOps | Nothing stopped a production start with development settings | Fixed | `998e9fe` |
| BUG-005 | Medium | Security | A NUL character in any text gave a server error (500), also at log-in | Fixed | `5eb7902` |
| BUG-006 | Medium | Security | Failed database statements wrote their values (personal data) to the error log | Fixed | `e7d6ed1` |
| BUG-007 | High | Security | The app kept the session token in plain settings, not secure device storage | Fixed | `0c4d6df` |
| BUG-008 | Medium | QA | An absurdly large page number crashed every list (500) | Fixed | `1e5001f` |
| BUG-009 | Low | DevOps | App offered to Android 7-9 and iOS 15, older than the supported versions | Fixed | `0c75ee2` |
| BUG-010 | Low | QA | Registration form refused passwords with Arabic letters or digits | Fixed | `f2b8f7a` |
| BUG-011 | Medium | UX | The app forgot the chosen language on every restart | Fixed | `0ba5d6e` |
| BUG-012 | Low | Security | A file that only starts like a picture is accepted as a picture | Open, recommendation only | — |
| BUG-013 | Medium | UX | Gold and green text is below the required contrast of 4.5:1 | Open, needs the team's design decision | — |

No Critical bug was found. Both High bugs are fixed. Two bugs stay open on purpose, with the reason next to each.

Honest notes on process:
- BUG-002, 003 and 004 went into one commit instead of three (they touch the same lines of `main.py`). Everything after that is one commit per bug.
- The full backend suite was run after BUG-006 (639 passed) and again at the end (see `PROGRESS.md`); between single fixes only the affected test folders were re-run, to save time. The full app suite was run after every app fix.

---

## BUG-001 · High · QA · a password reset could never be finished in the app
- **Steps:** Log-in page, "Forgot password?", enter the email, the server sends a link `ne3meh://reset?token=…`. Tap the link.
- **Expected (FR-OVAM-04):** the app opens a page to enter a new password.
- **Actual:** nothing. The app had no page for a new password and does not register the `ne3meh://` link. A user who forgot the password was locked out for good.
- **Root cause:** the team's front end only built the "request" half; the "confirm" call (`POST /auth/password-reset/confirm`) was never wired.
- **Fix:** new "I have the link" page (paste the link or the code, type the new password twice), new API calls `AccountsApi.resetToken` and `confirmPasswordReset`. Tests: `mobile/test_live/live_mode_test.dart` (two FR-OVAM-04 tests), `mobile/test/demo_screens_test.dart` (the new page in both languages and sizes).
- **Still open:** opening the page straight from the link (Android intent filter, iOS URL scheme) needs a build on real phones. Until then the user pastes the link. Tracked as risk R-48.

## BUG-002 · Medium · Security · no protective browser headers
- **Steps:** `curl -i localhost:8000/api/v1/health`.
- **Expected:** `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`, `Cache-Control: no-store`, and `Strict-Transport-Security` in production (OWASP A05).
- **Actual:** none of them. Uploaded files could be re-interpreted by a browser, and answers holding personal data could be cached by proxies.
- **Root cause:** never added; the System Design leaves it to "the hosting layer", which does not exist yet.
- **Fix:** small `SecurityHeaders` middleware in `backend/app/main.py`. Tests: `tests/audit/test_security_hardening.py::test_audit_sec_01_*`.

## BUG-003 · Low · Security · API documentation public in production
- **Steps:** open `/api/v1/docs` without logging in.
- **Actual:** the full list of all 137 endpoints, including the administrator ones, for anyone.
- **Fix:** documentation is served only when `ENV` is not `prod`. Test: `test_audit_sec_02_*`.

## BUG-004 · Medium · DevOps · production could start with development settings
- **Steps:** start the API with `ENV=prod` and the default database password, `EMAIL_PROVIDER=LOG`, `AI_PROVIDER=demo` or `CORS_ORIGINS=*`.
- **Expected:** a refusal with a clear message.
- **Actual:** it started. With `EMAIL_PROVIDER=LOG` password-reset links would be written to the log instead of being sent.
- **Fix:** `production_problems()` and `require_safe_production()` in `backend/app/core/config.py`, called by the API and the worker on start. Tests: `test_audit_sec_03_*` (9 cases).

## BUG-005 · Medium · Security · NUL character gives a server error
- **Steps:** `POST /auth/login` with email `"a\u0000@x.test"` (no account needed), or an offer whose name holds `\u0000`.
- **Expected (GR-04):** 400 `VALIDATION_ERROR`.
- **Actual:** 500 `SERVER_ERROR` and a long error in the log. Anyone on the internet could fill the error log and trip alarms.
- **Root cause:** PostgreSQL refuses text with the NUL character; the refusal was treated as an unknown failure.
- **Fix:** the refusal is answered as invalid input (`backend/app/main.py`). Nothing is stored. Tests: `tests/audit/test_hostile_input.py::test_audit_bug_005_*` (5 cases).

## BUG-006 · Medium · Security · personal data in the error log
- **Steps:** make any database statement fail (BUG-005 was one way) and read the log.
- **Actual:** the log line contained the statement's values: emails, names, phone numbers, and for account statements the password hash.
- **Root cause:** the database engine was created without `hide_parameters`.
- **Fix:** `hide_parameters=True` in `backend/app/core/db.py`. Test: `test_audit_bug_006_*`.
- **Limit:** the database's own message can still quote one offending value (for example a duplicate email). See risk R-09.

## BUG-007 · High · Security · session token in plain settings
- **Requirement:** NFR-SEC-07 "tokens in secure device storage".
- **Actual:** `mobile/lib/core/backend.dart` kept the token with `shared_preferences`: a plain file on Android, readable from a backup or a rooted phone.
- **Root cause:** when the team's front end replaced the earlier app, the earlier app's secure token store did not come along.
- **Fix:** `flutter_secure_storage` (Android Keystore, iOS Keychain). A token left by an older version is moved over once and deleted from the plain file. Tests: three NFR-SEC-07 tests in `mobile/test_live/live_mode_test.dart`. Checked in a real browser: log in, reload, still logged in.
- **Limit:** in the web build no truly secure storage exists; the token is encrypted but the key sits next to it. See risk R-07.

## BUG-008 · Medium · QA · huge page number crashes lists
- **Steps:** `GET /offers/mine?page=999999999999999999999` (any list).
- **Expected:** 400 `VALIDATION_ERROR`, field `page`, `VALUE_OUT_OF_RANGE`.
- **Actual:** 500 `SERVER_ERROR` (the row offset overflowed the database's integer).
- **Fix:** every page parameter now has an upper bound (`MAX_PAGE`, 1,000,000) in all 13 routers. Tests: `test_audit_bug_008_*` (3 lists).

## BUG-009 · Low · DevOps · wrong minimum Android and iOS versions
- **Requirement:** NFR-COMP-01/02: Android 10 or later, iOS 16 or later.
- **Actual:** the build files said Android 7 (API 24) and iOS 15, so stores would offer the app to systems nobody tested.
- **Fix:** `minSdk = 29`, iOS deployment target 16.0. Test: `mobile/test/platform_versions_test.dart`.
- **Limit:** no iOS build has ever been made (needs a Mac and an Apple account).

## BUG-010 · Low · QA · Arabic passwords refused at registration
- **Steps:** register with the password `كلمةسرية1`.
- **Expected (BR-OVAM-04):** accepted (8 or more characters, a letter and a digit). The server accepts it.
- **Actual:** the form said "weak password" because it only knew A to Z and 0 to 9.
- **Fix:** one shared rule `passwordMeetsRule` used by registration and password reset. Test: `mobile/test/password_rule_test.dart`.

## BUG-011 · Medium · UX · language forgotten on restart
- **Requirement:** FR-BIA-03 "remembered on the device".
- **Steps:** log in as an Arabic account, close and reopen the app (or reload the web page).
- **Actual:** the app came back in English every time. Found in a real browser session.
- **Fix:** the language is saved on the device whenever it changes and applied on start. Test: `FR-BIA-03` test in `mobile/test_live/live_mode_test.dart`.

## BUG-012 · Low · Security · a file that only starts like a picture is accepted (open)
- **Steps:** upload 8 bytes (just the PNG signature) as an offer photo.
- **Actual:** accepted and stored; it shows as a broken picture. HTML, SVG, programs and PDFs are correctly refused, and files are served with `nosniff`, so this cannot run code.
- **Why not fixed:** a real fix means decoding every picture on the server (a new dependency and a change of behaviour the documents do not ask for: GR-12 says "type from content"). Recommended for later: decode and re-save pictures, which also removes hidden location data from photos (see risk R-16).

## BUG-013 · Medium · UX & Accessibility · text colours below the required contrast (open)
- **Requirement:** NFR-USAB-05: contrast of at least 4.5:1.
- **Measured from `mobile/lib/core/theme.dart`:** gold `#B0843E` on the page background: 3.3. White on gold: 3.4. Green `#2E7D4F` on soft green: 4.3. Everything else passes (dark blue 14.6, grey 6.1, dark gold on soft gold 5.7, red on soft red 6.0).
- **Where:** gold is used as a text colour in about 29 places (for example the selected tab label), plus white labels on gold.
- **Why not fixed:** it changes the look the team designed, in many places, and each place needs an eye on its background. The demo shares these files.
- **Recommended fix (about an hour):** use the existing darker gold `goldInk` (`#7A5520`) for any text smaller than 18 pt, keep bright gold for large titles, icons and borders, and darken the green to about `#2A7449`. Question Q-12.
