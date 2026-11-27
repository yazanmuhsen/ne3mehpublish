# API contract — Module 2.8 NA (Notifications and Alerts)

**Sources:**
- DR §2.8 and GR-07, GR-15, FR-BIA-04, NFR-PERF-05, D-34.
- SD v1.2 §12 (pipeline, catalogue, senders) and ED-03, ED-04, ED-07, ED-12.
- openapi.yaml v1.1 (`/me/device-tokens`, `/notifications*`, schemas `Notification`, `Platform`).
- Approved answers Q-15, Q-16 and Q-17. Brief: [2.8-na.md](../plan/modules/2.8-na.md).

**Conventions (GR-04, [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps.
- Auth is `Authorization: Bearer <session.token>`.
- Lists: `?page=` (from 1), fixed `page_size` 20.

**Errors every authenticated endpoint can return** (GR-02 step 1): 401 `UNAUTHENTICATED`, 401 `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED`, 403 `ACCOUNT_DEACTIVATED`, 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`. These aren't repeated below.

No new error codes. Field codes come from the foundation: `FIELD_REQUIRED`, `LENGTH_INVALID`, `INVALID_FORMAT`.

## Enumerations
| Name | Values |
|---|---|
| `platform` | `ANDROID`, `IOS` |
| `event_code` | See the catalogue below (SD §12.2, Q-16) |
| `target_type` | Set by the emitting module. Defined now: `ACCOUNT` (2.1), `PROFILE_CHANGE_REQUEST` (2.1). Later modules add theirs in their contracts (for example `OFFER`, `REQUEST`, `MATCH`, `EXTRACTION`, `OPPORTUNITY`, `APPLICATION`, `REPORT`, `REVIEW`). |
| push status (internal) | `PENDING`, `SENT`, `FAILED`, `SKIPPED` |
| email status (internal) | `PENDING`, `SENT`, `FAILED`, `SKIPPED` |

### Event catalogue and channels
Every code exists in `EventCode` (`backend/app/modules/na/events.py`) and in the app's ARB catalogue.

| Code | Channels | Recipient | Emitted by |
|---|---|---|---|
| `ACCOUNT_APPROVED`, `ACCOUNT_REJECTED`, `ACCOUNT_REACTIVATED` | email + in-app + push | the organization | 2.1 |
| `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED` | email | the organization | 2.1 |
| `PASSWORD_RESET` | email | the account | 2.1 |
| `CHANGE_REQUEST_APPROVED`, `CHANGE_REQUEST_REJECTED` | in-app + push | the organization | 2.1 |
| `OFFER_EXPIRED`, `PROPOSAL_CANCELLED`, `MATCHED_OFFER_CANCELLED`, `DRAFTS_READY`, `EXTRACTION_FAILED`, `EXTRACTION_NO_ITEMS` | in-app + push | per DR §2.8 | 2.2, 2.3 (and 2.4 for `PROPOSAL_CANCELLED`) |
| `REQUEST_EXPIRED`, `REQUEST_CLOSED_DONATION_CONTINUES` | in-app + push | per DR §2.8 | 2.4 |
| `MATCH_PROPOSED`, `MATCH_ACCEPTED_BY_OTHER`, `MATCH_CONFIRMED`, `MATCH_REJECTED`, `MATCH_EXPIRED`, `MATCH_CANCELLED_COMPETING`, `MATCH_CANCELLED_WINDOW_ENDED`, `COUNTERPARTY_UNAVAILABLE` | in-app + push | per DR §2.8 | 2.5 (`COUNTERPARTY_UNAVAILABLE` also from 2.1 via P1) |
| `NEW_MESSAGE`, `ARRANGEMENT_PROPOSED`, `ARRANGEMENT_AGREED`, `ARRANGEMENT_REJECTED`, `ARRANGEMENT_CHANGED`, `COLLECTION_REMINDER`, `CONFIRM_HANDOFF`, `CONFIRMATION_REMINDER`, `DONATION_UNDER_REVIEW`, `DONATION_COMPLETED`, `DONATION_EXTENDED`, `DONATION_RESOLVED` | in-app + push | per DR §2.8 | 2.6, 2.7 |
| `REPORT_RECEIVED`, `REPORT_RESOLVED`, `REVIEW_DECISION`, `REVIEW_RESTORED`, `TAG_ADDED`, `TAG_REMOVED` | in-app + push | per DR §2.8 | 2.11, 2.13, 2.15 |
| `OPPORTUNITY_PUBLISHED`, `APPLICATION_RECEIVED`, `APPLICATION_WITHDRAWN`, `APPLICATION_ACCEPTED`, `APPLICATION_REJECTED`, `OPPORTUNITY_CHANGED`, `OPPORTUNITY_CANCELLED` | in-app + push | per DR §2.8 | 2.16 |

Email-only events never create an in-app row; in-app + push events never send email (GR-15).

### `params` of the events wired in this module (2.1)
User text in `params` is stored and shown as entered (GR-14, FR-BIA-04). Change events carry `previous` and `new` (FR-NA-04.1), with only the changed fields.

| Code | `params` | `target_type` / `target_id` | `dedupe_key` |
|---|---|---|---|
| `ACCOUNT_APPROVED` | `{}` | `ACCOUNT` / the account | `ACCOUNT_APPROVED:{account_id}:{status_log_id}` |
| `ACCOUNT_REJECTED` | `{"reason": "Licence unreadable"}` | `ACCOUNT` / the account | `ACCOUNT_REJECTED:{account_id}:{status_log_id}` |
| `ACCOUNT_REACTIVATED` | `{}` | `ACCOUNT` / the account | `ACCOUNT_REACTIVATED:{account_id}:{status_log_id}` |
| `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED` (email) | `{"reason": "…"}` | — | `{EVENT}:{account_id}:{status_log_id}` (email keys always start with the account id) |
| `PASSWORD_RESET` (email) | `{"link": "ne3meh://reset?token=…", "expires_at": "…"}`; the link is removed from the row once sent | — | `PASSWORD_RESET:{account_id}:{reset_token_id}` |
| `CHANGE_REQUEST_APPROVED` | `{"previous": {"name": "Al-Amal Restaurant"}, "new": {"name": "Al-Amal Foods"}}` (and/or `registration_number`) | `PROFILE_CHANGE_REQUEST` / the request | `CHANGE_REQUEST_APPROVED:{cr_id}` |
| `CHANGE_REQUEST_REJECTED` | `{"reason": "No proof", "requested": {"name": "Al-Amal Foods"}}` | `PROFILE_CHANGE_REQUEST` / the request | `CHANGE_REQUEST_REJECTED:{cr_id}` |
| `COUNTERPARTY_UNAVAILABLE` | defined by 2.5 (from P1's recipients; `match_id` in the payload becomes the target) | `MATCH` / the match | defined by 2.5 |

## Notification object
```json
{ "id": "9b0e6a52-3a0f-4a7e-8f0b-2d7c1c5e7a11",
  "event_code": "CHANGE_REQUEST_APPROVED",
  "params": { "previous": { "name": "Al-Amal Restaurant" }, "new": { "name": "Al-Amal Foods" } },
  "target_type": "PROFILE_CHANGE_REQUEST",
  "target_id": "5c1d2e3f-4a5b-4c6d-8e7f-901a2b3c4d5e",
  "read": false,
  "created_at": "2026-11-27T09:30:00Z" }
```
The app builds the text from `event_code` + `params` in the app language (ARB). The server keeps no rendered in-app text.

---

## N1. `POST /me/device-tokens` — register this device for push (PFR-NA-01)
**GR-02 checks:**
1. Authenticate.
2. Role: ORG or ADMIN.
3. Status gate: none (any status that can hold a session).
4. Org type: none.
5. Ownership: none.
6. State: none.

**Request:**
```json
{ "token": "fcm-registration-token-from-the-device…", "platform": "ANDROID" }
```

**Response:** 204, no body. The call is idempotent:
- A new token is stored for the caller and linked to this session.
- The same token already held by the caller: its session link and `last_registered_at` are updated.
- The same token held by another account: it moves to the caller (one device, one current account).

**Errors:** 400 `VALIDATION_ERROR`:
- `token`: `FIELD_REQUIRED`, `LENGTH_INVALID` (10–4096).
- `platform`: `FIELD_REQUIRED`, `INVALID_FORMAT`.

**Removal (no endpoint; Q-15):**
- `POST /auth/logout` deletes the token linked to that session.
- Suspension or deactivation deletes all of the account's tokens.
- FCM "unregistered" or "invalid" deletes that token.
- Idle expiry keeps it.

## N2. `GET /notifications` — notification center (FR-NA-05)
**GR-02 checks:**
1. Authenticate.
2. Role: ORG or ADMIN.
3. Status gate: PENDING, REJECTED, APPROVED (Suspended and Deactivated never get past authentication).
4. Org type: none.
5. Ownership: the caller's own rows only, filtered in the query.
6. State: none.

**Query:** `unread_only` (boolean, default false), `page` (≥ 1, default 1).

**Response 200** (newest first by `created_at`, then id; GR-13):
```json
{ "items": [ { "id": "…", "event_code": "ACCOUNT_APPROVED", "params": {}, "target_type": "ACCOUNT",
               "target_id": "3f2b8c1e-0a44-4d7e-9b1a-5c6d7e8f9a01", "read": false, "created_at": "2026-11-27T09:30:00Z" } ],
  "page": 1, "page_size": 20, "total": 1, "unread_count": 1 }
```
`unread_count` counts all of the caller's unread rows, whatever the page or filter. The app's badge uses it.

**Errors:** 400 `VALIDATION_ERROR` (`page`: `VALUE_OUT_OF_RANGE`; `unread_only`: `INVALID_FORMAT`).

## N3. `POST /notifications/{id}/read` — mark one read (FR-NA-05)
**GR-02 checks:** steps 1–4 as N2. Step 5: the caller must be the recipient; anyone else's id, or an unknown id → 404 `NOT_FOUND` (never 403). Step 6: none.

**Response:** 204. Marking an already-read row changes nothing (GR-08).

**Errors:** 404 `NOT_FOUND`; 400 `VALIDATION_ERROR` when `id` is not a UUID.

## N4. `POST /notifications/read-all` — mark all read (FR-NA-05)
**GR-02 checks:** as N2.

**Response:** 204. Every unread row of the caller gets `read_at = now`. Rows created after the call stay unread.

---

## Push message (FCM; app ⇄ backend contract)
- **`notification`**: `title` and `body`, rendered on the server in the recipient's `preferred_language` at send time (FR-BIA-04). User text (reasons, names) is inserted as entered.
- **`data`** (all strings): `notification_id`, `event_code`, `target_type`, `target_id` (empty when null).
- **Android:** channel `ne3meh_default`, high priority, so delivery works while the app is closed (PFR-NA-01).

**Tap handling (app):**
1. Mark the notification read (N3).
2. Open the screen for `target_type` / `target_id`.
3. If no session: log in first, then open it.
4. Unknown targets open the notification center.

## Email (GR-15)
- Sent only for `ACCOUNT_APPROVED`, `ACCOUNT_REJECTED`, `ACCOUNT_REACTIVATED`, `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED` and `PASSWORD_RESET`, to the account's email.
- Subject and body come from AR/EN templates in the recipient's `preferred_language`; Arabic emails are right-to-left (HTML `dir="rtl"`) with a plain-text part.
- Account emails go out whatever the account's status (a suspension email reaches a Suspended account).

## Internal API (other modules; inside the caller's transaction, ED-04)
```python
from app.modules.na import EventCode, notify, send_account_email

notify(session, recipients: Iterable[uuid.UUID], event: EventCode, params: dict,
       target: tuple[str, uuid.UUID] | None = None, dedupe_extra: str | None = None) -> None
#   - In-app + push events only (an email-only event raises ValueError).
#   - Writes one notification row per recipient that is not Suspended/Deactivated (FR-NA-02).
#   - dedupe_key = f"{event}:{target_id}[:{dedupe_extra}]"; a repeat for the same recipient does nothing (ED-12).

send_account_email(session, account_id: uuid.UUID, event: EventCode, params: dict, dedupe_extra: str | None = None) -> None
#   - Account events and PASSWORD_RESET only (GR-15; anything else raises ValueError).
#   - Writes one email_outbox row; sent whatever the status.
```
**Delivery (workers, after commit):**
- Push: back-off 1, 2, 4, 8, 16 min; FAILED after 6 attempts.
- Recipient Suspended or Deactivated at send time → SKIPPED.
- No device token → SKIPPED (`NO_DEVICE`); the in-app row still exists.
- Email: same back-off and limit.
- Polling every 2 s meets the 1-minute target (NFR-PERF-05).

## Configuration
| Setting | Values | Default |
|---|---|---|
| `PUSH_PROVIDER` | `LOG`, `FCM` | `LOG` |
| `FCM_CREDENTIALS_FILE` | path to the service-account JSON (kept out of git) | — |
| `EMAIL_PROVIDER` | `LOG`, `SMTP` | `LOG` |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM`, `SMTP_STARTTLS` | the mail relay; development uses Mailpit (`localhost:1025`, inbox at http://localhost:8025) | — |
