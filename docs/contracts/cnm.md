# API contract — Module 2.4 CNM (Charity Needs Management)

**Sources:**
- DR Part I §5, §2.4 (and §2.5 FR-AIDM-07 for the ledger callers).
- openapi.yaml v1.1: `/requests*` and the request schemas.
- SD v1.2 §6, §7.3, §9.2, §12.3.
- Brief: [2.4-cnm.md](../plan/modules/2.4-cnm.md) (C1–C6, Q-21, Q-22).

**Conventions (GR-04, [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps, dates `YYYY-MM-DD`, times `HH:MM` (Asia/Amman).
- Lists: `page` from 1, `page_size` 20, newest first.
- **Quantities are decimal strings** in responses; requests accept a string or a number (C1).
- Categories and units are the 2.2 lists (Part I §5).

**Errors every authenticated endpoint can return:** 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`, 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`.

## Enumerations
| Name | Values |
|---|---|
| `status` (effective) | `OPEN`, `MATCHED`, `FULFILLED`, `CLOSED`, `EXPIRED` (last three final) |
| `urgency` | `LOW` (default), `MEDIUM`, `HIGH` |
| Ledger `state` | `CONFIRMED`, `COMPLETED`, `RELEASED` |
| Status-log `event` | `CREATED` (T1), `FULLY_MATCHED` (T2), `QUANTITY_EDITED_TO_MATCHED` (T3), `RELEASED_REOPENED` (T4), `FULFILLED` (T5), `CLOSED` (T6/T7), `EXPIRED` (T8) |
| `allowed_actions` | `EDIT` (effective OPEN), `CLOSE` (effective OPEN or MATCHED) |

**Effective status (GR-09):** a stored `OPEN` request whose `open_until` is before today (Asia/Amman) is `EXPIRED` everywhere. MATCHED requests never expire.

## Field validation → `fields[].code`
| Field | Rule | Codes |
|---|---|---|
| item_name | optional; 2–100 after trim; blank → null | `LENGTH_INVALID` |
| category, unit | listed values | `FIELD_REQUIRED`, `INVALID_FORMAT` |
| quantity | > 0, ≤ 100000; whole for PIECES/BOXES; ≤ 2 decimals | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE`, `INVALID_FORMAT` |
| urgency | listed; default LOW when omitted on create | `INVALID_FORMAT` |
| needed_by | required for HIGH; not before today when set or changed | `FIELD_REQUIRED`, `START_IN_PAST` |
| open_until | required; not before today when set or changed; on or before needed_by | `FIELD_REQUIRED`, `START_IN_PAST`, `VALUE_OUT_OF_RANGE` |
| notes | ≤ 500 after trim | `LENGTH_INVALID` |
| address_text / latitude / longitude | 1–200; −90..90 / −180..180 | `FIELD_REQUIRED`, `LENGTH_INVALID`, `VALUE_OUT_OF_RANGE` |
| handling_required.* | true / false (default false) | `INVALID_FORMAT` |
| collection_windows | 1–10 | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE` |
| collection_windows[i].date | not after needed_by | `VALUE_OUT_OF_RANGE` |
| collection_windows[i] | end after start (`end_time`: `VALUE_OUT_OF_RANGE`); no overlap with an earlier window (`VALUE_OUT_OF_RANGE`); a new or changed window must not have ended (`START_IN_PAST`) | as stated |
| item_name / category / unit (edit with a confirmed match) | locked | `FIELD_LOCKED` |
| quantity (edit with a confirmed match) | ≥ matched_quantity | `QUANTITY_BELOW_MATCHED` |

## Request object (owner / administrator)
```json
{ "request": {
  "id": "8c1a…", "owner_id": "4e2b…", "status": "OPEN", "version": 1,
  "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "8.00", "unit": "KG",
  "matched_quantity": "6.00", "remaining_quantity": "2.00",
  "urgency": "HIGH", "needed_by": "2026-12-05", "open_until": "2026-12-03", "notes": null,
  "address_text": "University St 45, Amman", "latitude": 32.0136, "longitude": 35.8711,
  "handling_required": { "refrigerated": false, "sealed_packaging": true, "fits_passenger_car": false },
  "collection_windows": [ { "id": "w1…", "date": "2026-12-01", "start_time": "10:00", "end_time": "12:00" } ],
  "matches": [ { "match_id": "m1…", "offer_id": "o1…", "offer_quantity": "6.00", "offer_unit": "KG",
                 "counted_quantity": "6.00", "state": "CONFIRMED" } ],
  "pending_proposals_count": 0, "allowed_actions": ["EDIT", "CLOSE"],
  "created_at": "2026-11-29T08:00:00Z", "updated_at": "2026-11-29T08:00:00Z" } }
```
- `matches` lists the ledger entries, newest first; they are empty until 2.5.
- `allowed_actions` is empty for administrators.
- No contact details are ever included (PFR-CNM-02).

---

## 1. `POST /requests` — create (FR-CNM-01..03, 06; PFR-CNM-03; T1)
**GR-02:** ORG → Approved → RECEIVER (else 403 `FORBIDDEN`).

**Request:**
```json
{ "client_request_id": "…", "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "8", "unit": "KG",
  "urgency": "HIGH", "needed_by": "2026-12-05", "open_until": "2026-12-03",
  "address_text": "University St 45, Amman", "latitude": 32.0136, "longitude": 35.8711,
  "handling_required": { "sealed_packaging": true },
  "collection_windows": [ { "date": "2026-12-01", "start_time": "10:00", "end_time": "12:00" } ] }
```

**Responses:**
- 201 `{request}`: OPEN, version 1, matched 0; logged CREATED (ORGANIZATION); TR4 after commit.
- 200 `{request}`: a repeat `client_request_id` returns the stored request (GR-08).

**Errors:** 400 `VALIDATION_ERROR`.

## 2. `GET /requests/mine?status=&page=` (PFR-CNM-01)
**GR-02:** ORG → Approved → RECEIVER.

**Response 200:**
```json
{ "items": [ { "id": "…", "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "8.00", "remaining_quantity": "2.00",
               "unit": "KG", "urgency": "HIGH", "status": "OPEN", "open_until": "2026-12-03", "created_at": "…" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
The `status` filter applies to the effective status.

## 3. `GET /requests/{id}`
**GR-02:** ORG (Approved; must be the owner, else 404) or ADMIN (any request).

**Response 200:** `{request}`.

## 4. `PATCH /requests/{id}` — edit (FR-CNM-04)
**GR-02:** RECEIVER owner (else 404) → effective OPEN (else 409 `INVALID_STATUS` with `current_status`, EXPIRED included).

**Request:** `expected_version` (required) plus any create field except `client_request_id`. `collection_windows` replaces the set; equal windows keep their ids.

**Responses:**
- 200 `{request, cancelled_proposals_count}`:
  - in one transaction: the edit, version + 1, an edit record (old/new), P3 (REQUEST_EDITED) and outbox rows;
  - if quantity = matched and > 0 → MATCHED (T3, logged);
  - after commit: TR5.
- 200 with nothing written: a no-op.

**Errors:**
- 409 `REQUEST_CHANGED` (`current_version`).
- 400 `VALIDATION_ERROR`, including `FIELD_LOCKED` and `QUANTITY_BELOW_MATCHED`.

## 5. `POST /requests/{id}/close` — close (FR-CNM-04, T6/T7)
**GR-02:** RECEIVER owner → effective OPEN or MATCHED (else 409 `INVALID_STATUS`).

**Request:** `{ "reason": "Covered by another donor" }`. Optional, ≤ 500 characters after trim.

**Response 200:** `{ "request": {…status CLOSED…}, "cancelled_proposals_count": 1 }`.
- P3 (REQUEST_CLOSED) runs in the same transaction.
- Confirmed matches continue; each of their donors gets `REQUEST_CLOSED_DONATION_CONTINUES`.

## 6. `GET /requests/{id}/history`
**GR-02:** owner or ADMIN.

**Response 200:** `History` (status changes and edits, newest first, with actor names), as 2.2.

---

## Internal API (other modules; inside the caller's transaction, under the request lock)
```python
from app.modules.cnm import ledger, rules, transitions as T

ledger.apply_confirmed_match(session, request_id, match_id, offer_id, offer_quantity: Decimal, offer_unit: str) -> LedgerResult
#   I2: idempotent per match_id. Refused with 409 REQUEST_UNAVAILABLE unless the request is effectively OPEN (Q-22).
#   counted = min(offer_quantity, remaining) for the same unit, else 0; M += counted; remaining 0 → MATCHED (T2).
ledger.release_match(session, match_id) -> LedgerResult | None
#   I3: CONFIRMED → RELEASED once; M -= counted; MATCHED + remaining > 0 → OPEN (T4);
#   MATCHED + no CONFIRMED left + remaining 0 → FULFILLED (T5); CLOSED/EXPIRED → no status change.
ledger.complete_match(session, match_id) -> LedgerResult | None
#   I4: CONFIRMED → COMPLETED once; MATCHED + no CONFIRMED left → FULFILLED (T5); CLOSED/EXPIRED → no status change.
# LedgerResult: counted, remaining, request_status, fully_covered (remaining == 0)

rules.effective_status(request, today) -> str
rules.is_matchable(request, owner, today) -> bool       # effective OPEN, remaining > 0, owner Approved (PFR-CNM-03)
rules.active_request_clause(today)                      # the same as SQL (2.5)
rules.request_visibility(session, viewer, request) -> "ADDRESS" | "PUBLIC" | "NONE"   # PFR-CNM-02
rules.request_public_out(session, request) -> dict      # RequestPublic (no address, no contacts)
```
