# API contract — Module 2.6 DCC (Donation Coordination and Communication)

**Sources:** DR §2.6, D-19…D-22, GR-16; openapi v1.1 Donations tag; SD v1.2 §7.6–7.7; brief [2.6-dcc.md](../plan/modules/2.6-dcc.md) (C1–C14).

**Conventions:** base `/api/v1`; JSON UTF-8; UUID ids; timestamps ISO-8601 UTC; dates `YYYY-MM-DD`, times `HH:MM` (Asia/Amman); quantities as decimal strings; lists 20 per page. Common errors: 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`, 500, 503.

A **donation** is a match with `confirmed_at` (D-19); its id is the match id.

## GR-02 per endpoint
| Endpoint | Role / org type | Ownership | State |
|---|---|---|---|
| `GET /donations` | ORG (DONATOR, RECEIVER) or ADMIN | own (donor or receiver); ADMIN all | — |
| `GET /donations/{id}` | ORG (DONATOR, RECEIVER) or ADMIN | party, else NOT_FOUND; ADMIN any | — |
| `GET /donations/{id}/messages` | ORG or ADMIN | party; ADMIN only with an unresolved DONATION report or offer UNDER_REVIEW, else 403 `FORBIDDEN` | — |
| `POST /donations/{id}/messages` | ORG or ADMIN | as above | offer MATCHED / COLLECTED / UNDER_REVIEW, else 409 `INVALID_STATUS` |
| `POST …/arrangement/proposals` | ORG | party | offer MATCHED (`INVALID_STATUS`); `ARRANGEMENT_CHANGED` |
| `POST …/arrangement/accept` | ORG | party | PROPOSED by the other side (else `INVALID_STATUS`); offer MATCHED; `ARRANGEMENT_CHANGED`; `HANDOFF_CONTACT_REQUIRED` |
| `POST …/arrangement/reject` | ORG | party | as accept (no contact needed) |
| `PUT /donations/{id}/handoff-contact` | ORG | party | offer MATCHED / COLLECTED / UNDER_REVIEW |
| `POST /donations/{id}/reports` | ORG | party | one unresolved per reporter (`ALREADY_EXISTS`) |

## List — `GET /donations?view=ACTIVE|COMPLETED|CANCELLED&page=`
Default `ACTIVE`; newest confirmed first.
```json
{ "items": [ { "id": "m1…", "view": "ACTIVE", "offer_status": "MATCHED", "match_status": "CONFIRMED",
               "item_name": "Rice", "category": "PACKAGED_FOOD", "offer_quantity": "20.00", "unit": "KG",
               "counterparty": { "id": "a2…", "name": "Al-Khair Charity" }, "confirmed_at": "2026-11-21T09:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
Administrators: `counterparty` = the receiver.

## Donation page — `GET /donations/{id}` → `{ "donation": … }`
```json
{ "donation": {
  "id": "m1…", "view": "ACTIVE", "my_side": "DONOR", "offer_status": "MATCHED", "match_status": "CONFIRMED",
  "offer": { "…": "OfferPublic" }, "request": { "…": "RequestPublic" },
  "offer_quantity": "20.00", "counted_quantity": "20.00", "received_quantity": null,
  "donor": { "id": "a1…", "name": "Jasmine Restaurant" }, "receiver": { "id": "a2…", "name": "Al-Khair Charity" },
  "pickup_location": { "address_text": "12 Rainbow St, Amman", "latitude": 31.95, "longitude": 35.92 },
  "request_location": { "address_text": "University St 45, Amman", "latitude": 32.01, "longitude": 35.87 },
  "arrangement": {
    "status": "PROPOSED", "version": 3, "proposed_by_side": "RECEIVER",
    "proposal": { "transport_method": "CHARITY_COLLECTS", "date": "2026-11-22", "start_time": "10:30",
                  "location_text": "12 Rainbow St, Amman", "notes": "White van" },
    "agreed": { "…": "the last agreed values or null" }, "agreed_at": null,
    "can_accept": true, "can_reject": true },
  "arrangement_prefill": { "date": "2026-11-22", "start_time": "10:00",
                           "locations": { "CHARITY_COLLECTS": "12 Rainbow St, Amman", "DONOR_DELIVERS": "University St 45, Amman", "OTHER": "" } },
  "handoff_contacts": [ { "side": "DONOR", "name": "Ali Saleh", "phone": "+962791234567", "updated_at": "…" },
                        { "side": "RECEIVER", "name": "Huda Kamal", "phone": "+962781112233", "updated_at": "…" } ],
  "confirmations": [], "outcome": null, "under_review": null,
  "conversation": { "can_read": true, "can_post": true },
  "my_open_report": null,
  "allowed_actions": ["ACCEPT_ARRANGEMENT", "REJECT_ARRANGEMENT", "PROPOSE_ARRANGEMENT", "EDIT_CONTACT", "REPORT_PROBLEM", "CANCEL_OFFER"],
  "timeline": [ { "at": "…", "source": "MATCH", "event": "CONFIRMED", "actor_name": "Al-Khair Charity", "detail": null },
                { "at": "…", "source": "ARRANGEMENT", "event": "PROPOSED", "actor_name": "Jasmine Restaurant", "detail": null } ],
  "confirmed_at": "2026-11-21T09:00:00Z" } }
```
- `my_side` null for administrators. `my_open_report` = `{ "id", "status", "created_at" }` of my unresolved report, or null.
- `pickup_location`, `request_location`, `arrangement`, `handoff_contacts`: to parties while the match is CONFIRMED or COMPLETED, else null / []; administrators always (C12).
- `confirmations`, `outcome`, `under_review` are filled by 2.7 (empty / null until then).
- Timeline newest first: match events from `confirmed_at` on, arrangement log entries.

## Messages
`GET /donations/{id}/messages?page=` → oldest first:
```json
{ "items": [ { "id": "msg1…", "sender_type": "ORGANIZATION", "sender_name": "Al-Khair Charity", "mine": false,
               "body": "We can come at 10:30.", "created_at": "…" },
             { "id": "msg2…", "sender_type": "ADMIN", "sender_name": "Administrator", "mine": false, "body": "…", "created_at": "…" } ],
  "page": 1, "page_size": 20, "total": 2 }
```
`POST /donations/{id}/messages` `{ "client_request_id": "…", "body": "On my way" }` → 201 `{ "message": … }` (200 on a repeat of the same `client_request_id`).
Errors: 400 `VALIDATION_ERROR` (`body` `FIELD_REQUIRED` / `LENGTH_INVALID`), 403 `FORBIDDEN` (administrator without access), 404, 409 `INVALID_STATUS` + `current_status` (offer not Matched / Collected / Under Review — read-only, AC-DCC-01).
Effects: `NEW_MESSAGE` `{sender_name}` to the other party (an administrator's message → both parties); an administrator's message also writes AdminActionLog `DONATION_MESSAGE`.

## Arrangement
`POST /donations/{id}/arrangement/proposals`
```json
{ "transport_method": "CHARITY_COLLECTS", "date": "2026-11-22", "start_time": "10:30",
  "location_text": "12 Rainbow St, Amman", "notes": "White van", "expected_version": 2 }
```
→ 200 `{ "arrangement": … }` with status PROPOSED, version + 1, `proposed_by_side` = mine; `agreed` kept.
`expected_version`: omit or null only for the first proposal; otherwise required.
| Error | When |
|---|---|
| 400 `VALIDATION_ERROR` | `transport_method` `FIELD_REQUIRED`/`INVALID_FORMAT`; `date` `START_IN_PAST` (date + time before now) or `VALUE_OUT_OF_RANGE` (food after expiry); `start_time` `INVALID_FORMAT`; `location_text` `FIELD_REQUIRED`/`LENGTH_INVALID` (1–200); `notes` `LENGTH_INVALID` (≤ 500) |
| 409 `INVALID_STATUS` + `current_status` | offer not MATCHED |
| 409 `ARRANGEMENT_CHANGED` + `current_version` | stale or missing `expected_version` |

Events: first proposal / counter-proposal → `ARRANGEMENT_PROPOSED`; a proposal while an agreement exists → `ARRANGEMENT_CHANGED` with `{previous: {…agreed}, new: {…}}` (AC-DCC-03).

`POST …/arrangement/accept` `{ "expected_version": 3 }` → AGREED; proposal copied to `agreed`, `agreed_at` set; `ARRANGEMENT_AGREED` to the proposer.
Errors: 409 `INVALID_STATUS` (not PROPOSED, my own proposal, or offer not MATCHED), `ARRANGEMENT_CHANGED`, `HANDOFF_CONTACT_REQUIRED` (I have no contact).

`POST …/arrangement/reject` `{ "expected_version": 3, "reason": "Too early" }` → REJECTED (`agreed` kept); `ARRANGEMENT_REJECTED` `{reason}` to the proposer. Errors: 400 (`reason` `LENGTH_INVALID` > 500), 409 as accept (no contact check).

## Handoff contact — `PUT /donations/{id}/handoff-contact`
`{ "name": "Ali Saleh", "phone": "+962 79 123 4567" }` → 200 `{ "contact": { "side": "DONOR", "name": "Ali Saleh", "phone": "+962791234567", "updated_at": "…" } }`.
Spaces and dashes are removed from the phone; then `^\+?[0-9]{8,15}$`. Errors: 400 (`name` `LENGTH_INVALID` 2–100, `phone` `PHONE_INVALID`), 404, 409 `INVALID_STATUS` (offer not Matched / Collected / Under Review). Logged (old/new) in the arrangement log.

## Report a problem — `POST /donations/{id}/reports`
`{ "client_request_id": "…", "problem_type": "NO_SHOW", "description": "Nobody came at 10:30." }` → 201 `{ "report": { "id", "status": "OPEN", "created_at" } }` (200 on a repeat).
`problem_type`: `NO_SHOW`, `ITEM_MISMATCH`, `QUALITY_ISSUE`, `CONDUCT`, `OTHER`. Errors: 400 (`description` `LENGTH_INVALID` 10–1000, `problem_type` `INVALID_FORMAT`), 403 `FORBIDDEN` (administrators), 404, 409 `ALREADY_EXISTS` (I have an unresolved report on this donation).
Effects: `REPORT_RECEIVED` to the reporter; donation status unchanged; administrators may now read and post in the conversation; the report waits in the 2.11 queue.

## Notifications
| Event | To | Params |
|---|---|---|
| `NEW_MESSAGE` | the other party (administrator message: both) | `sender_name` |
| `ARRANGEMENT_PROPOSED` | the other party | `date`, `start_time` |
| `ARRANGEMENT_CHANGED` | the other party | `previous`, `new` (values) |
| `ARRANGEMENT_AGREED` | the proposer | `date`, `start_time` |
| `ARRANGEMENT_REJECTED` | the proposer | `reason` |
| `REPORT_RECEIVED` | the reporter | `report_id` |
All with target `("MATCH", donation id)`.
