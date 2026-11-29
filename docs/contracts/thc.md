# API contract — Module 2.7 THC (Transportation and Handoff Coordination)

**Sources:** DR §2.7, BR-DCM-09, D-23…D-25, FR-NA-03.1; openapi v1.1 (Donations / admin donations); SD v1.2 §7.6–7.7; brief [2.7-thc.md](../plan/modules/2.7-thc.md) (C1–C11).
Conventions as in [dcc.md](dcc.md). The donation id is the match id.

## GR-02 per endpoint
| Endpoint | Role / org type | Ownership | State |
|---|---|---|---|
| `POST /donations/{id}/confirmations` | ORG (DONATOR, RECEIVER) | party, once (`ALREADY_RESPONDED`) | C3, else `INVALID_STATUS` |
| `POST /admin/donations/{id}/under-review` | ADMIN | — (404 if not a donation) | offer MATCHED/COLLECTED (`INVALID_STATUS`); unresolved DONATION report (`NO_OPEN_REPORT`) |
| `POST /admin/donations/{id}/extend` · `/complete` · `/cancel` | ADMIN | — | offer UNDER_REVIEW (`INVALID_STATUS`) |
| `GET /donations?under_review=true` | ADMIN (ignored for organizations) | — | — |

## Confirm — `POST /donations/{id}/confirmations`
```json
{ "answer": "RECEIVED", "received_quantity": "9", "note": "One box was missing." }
```
`answer`: donor `HANDED_OVER` | `DID_NOT_HAPPEN`; charity `RECEIVED` | `DID_NOT_HAPPEN`. `reason` with `DID_NOT_HAPPEN`.
→ 200 `{ "donation": Donation }` (the page from [dcc.md](dcc.md) with the fields below).
| Error | When |
|---|---|
| 400 `answer` `INVALID_FORMAT` | an answer of the other side |
| 400 `received_quantity` `FIELD_REQUIRED` / `VALUE_OUT_OF_RANGE` (≤ 0 or > offer quantity) / `INVALID_FORMAT` (decimals) | RECEIVED |
| 400 `note` `FIELD_REQUIRED` (quantity differs) / `LENGTH_INVALID` (> 500) | RECEIVED |
| 400 `reason` `REASON_REQUIRED` / `LENGTH_INVALID` | DID_NOT_HAPPEN |
| 404 | not a party |
| 409 `INVALID_STATUS` + `current_status` | no agreed arrangement yet (while Matched/Collected), or a final offer |
| 409 `ALREADY_RESPONDED` | my side already answered |

Effects (C4): T8 / T11 / P5 / outcome COMPLETED and `DONATION_COMPLETED` to both; or Under Review (`DONATION_UNDER_REVIEW` to both parties and administrators).

## Donation page additions (`GET /donations/{id}`)
```json
"confirmations": [ { "side": "DONOR", "answer": "HANDED_OVER", "received_quantity": null, "note": null, "reason": null, "at": "…" },
                   { "side": "RECEIVER", "answer": "RECEIVED", "received_quantity": "9.00", "note": "One box was missing.", "reason": null, "at": "…" } ],
"outcome": { "outcome": "COMPLETED", "reason": null, "actor_type": "ORGANIZATION", "at": "…" },
"under_review": { "since": "…", "route": "DID_NOT_HAPPEN", "review_deadline_at": "…", "age_hours": 3 },
"received_quantity": "9.00",
"allowed_actions": ["CONFIRM_RECEIVED", "CONFIRM_DID_NOT_HAPPEN", "…"]
```
- `under_review` is set only while the offer is UNDER_REVIEW. Routes: `CONFIRMATION_TIMEOUT`, `DID_NOT_HAPPEN`, `CONFLICT`, `NO_CONFIRMATION_AFTER_AGREED_TIME`, `NO_ARRANGEMENT`, `ADMIN_REPORT`.
- Party actions: `CONFIRM_HANDED_OVER` (donor) / `CONFIRM_RECEIVED` (charity) and `CONFIRM_DID_NOT_HAPPEN` while it may confirm (C3).
- Administrator actions: `ADMIN_MOVE_UNDER_REVIEW` (Matched/Collected with an open report), `ADMIN_EXTEND`, `ADMIN_COMPLETE`, `ADMIN_CANCEL` (Under Review).
- Timeline adds `OFFER` (status log) and `CONFIRMATION` entries.

## Administrator actions — body `{ "reason": "Checked with both parties." }` (required, trimmed, ≤ 500) → 200 `{ "donation": … }`
| Action | Effect | Notifications |
|---|---|---|
| `under-review` | T10/T12 ADMIN, route ADMIN_REPORT | `DONATION_UNDER_REVIEW` (parties + administrators) |
| `extend` | `review_deadline_at` = now + 48 h; status unchanged | `CONFIRMATION_REMINDER` to each missing side; `DONATION_EXTENDED` to both |
| `complete` | T13 ADMIN + P5 (match COMPLETED, ledger completed) + outcome COMPLETED | `DONATION_RESOLVED` to both |
| `cancel` | T14 + P4 ADMIN (CANCELLED_BY_ADMIN, quantity released, matching re-run) + outcome FAILED_COLLECTION | `DONATION_RESOLVED` to both |
Each writes one AdminActionLog row (`DONATION_UNDER_REVIEW` / `DONATION_EXTENDED` / `DONATION_COMPLETED` / `DONATION_CANCELLED`).
Errors: 400 (`reason`), 403 for organizations, 404, 409 `INVALID_STATUS` / `NO_OPEN_REPORT`.

## Under Review list — `GET /donations?under_review=true&page=` (administrators)
DonationSummary items (oldest Under Review first) with `under_review_age_hours` and `highlight` (age > `under_review_highlight_days`, default 5).

## Timers (every minute, C5)
| When | Event |
|---|---|
| AGREED, agreed time − 24 h / − 2 h | `COLLECTION_REMINDER` `{hours: 24 / 2, date, start_time}` to both |
| agreed time reached, side unconfirmed | `CONFIRM_HANDOFF` to that side |
| one confirmation + 24 h | `CONFIRMATION_REMINDER` to the missing side |
| one confirmation + 48 h (review deadline) | Under Review CONFIRMATION_TIMEOUT |
| no confirmation, agreed time + 48 h | Under Review NO_CONFIRMATION_AFTER_AGREED_TIME |
| never agreed, confirmed_at + 7 days | Under Review NO_ARRANGEMENT |
Values come from Part I §6 settings.
