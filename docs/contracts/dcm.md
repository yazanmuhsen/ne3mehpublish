# API contract — Module 2.2 DCM (Donation Creation and Management)

**Sources:**
- DR Part I §5 and §2.2.
- openapi.yaml v1.1: `/offers*` and the offer schemas.
- SD v1.2 §6, §7.1, §9.2, §12.3.
- Brief: [2.2-dcm.md](../plan/modules/2.2-dcm.md) (C1–C5, Q-18, Q-19).

**Conventions (GR-04, [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, timestamps ISO-8601 UTC, dates `YYYY-MM-DD`, times `HH:MM` (Asia/Amman).
- Lists: `page` from 1, `page_size` 20, newest first.
- **Quantities are decimal strings** in responses (`"12.50"`); requests accept a string or a number (C1).

**Errors every authenticated endpoint can return:** 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`, 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`. Not repeated below.

## Enumerations
| Name | Values |
|---|---|
| `category` | `COOKED_FOOD`, `PACKAGED_FOOD`, `FRESH_PRODUCE` (food), `CLOTHING`, `CLEANING_SUPPLIES`, `FURNITURE`, `SCHOOL_SUPPLIES`, `HYGIENE_PRODUCTS`, `OTHER` |
| `unit` | `KG`, `PIECES`, `BOXES`, `LITRES` |
| `status` (effective) | `DRAFT`, `AVAILABLE`, `MATCHED`, `COLLECTED`, `UNDER_REVIEW`, `COMPLETED`, `CANCELLED`, `EXPIRED` |
| `origin` | `MANUAL`, `AI` |
| Status-log `event` | `CREATED` (T1), `CONFIRMED_FROM_DRAFT` (T3), `MATCHED` (T5), `CANCELLED` (T6/T9/T14), `EXPIRED` (T7), `COLLECTED` (T8), `UNDER_REVIEW` (T10/T12), `COMPLETED` (T11/T13) |
| Edit-record `kind` | `EDIT`, `PHOTO_ADDED`, `PHOTO_REMOVED` |
| `allowed_actions` | `EDIT`, `CANCEL`, `ADD_PHOTO`, `REMOVE_PHOTO` (owner only) |

**Effective status (GR-09):** a stored `AVAILABLE` offer whose `availability_end` is before today (Asia/Amman) is `EXPIRED` everywhere: responses, filters, checks and matching.

## Field validation (FR-DCM-02/03, Part I §5) → `fields[].code` (Q-19)
| Field | Rule | Codes |
|---|---|---|
| item_name | 2–100 after trim | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| category, unit | listed values | `FIELD_REQUIRED`, `INVALID_FORMAT` |
| quantity | > 0 and ≤ 100000; whole for PIECES/BOXES; ≤ 2 decimals for KG/LITRES | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE`, `INVALID_FORMAT` |
| expiry_date | required for food; not before today; ignored as null for non-food | `FIELD_REQUIRED`, `START_IN_PAST` |
| availability_start | not before today when set or changed | `FIELD_REQUIRED`, `START_IN_PAST` |
| availability_end | on or after start (same day allowed, Q-20); not before today; food: on or before expiry | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE`, `START_IN_PAST` |
| notes | ≤ 500 after trim | `LENGTH_INVALID` |
| pickup_address_text | 1–200 | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| pickup_latitude / pickup_longitude | −90..90 / −180..180 | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE` |
| handling.* | true / false / null (null = unanswered = No for matching) | `INVALID_FORMAT` |
| collection_windows | 1–10 | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE` |
| collection_windows[i].date | inside [availability_start, availability_end] | `FIELD_REQUIRED`, `VALUE_OUT_OF_RANGE` |
| collection_windows[i].start_time / end_time | `HH:MM`; end after start, same date | `FIELD_REQUIRED`, `INVALID_FORMAT`, `VALUE_OUT_OF_RANGE` (on `end_time`) |
| collection_windows[i] | no overlap with an earlier window (touching allowed); a new or changed window must not have ended (in progress is fine) | `VALUE_OUT_OF_RANGE` (overlap), `START_IN_PAST` (ended) |

## Offer object (owner and administrator view)
```json
{ "offer": {
  "id": "5d1f…", "owner_id": "3f2b…", "status": "AVAILABLE", "origin": "MANUAL", "version": 2,
  "item_name": "Rice and chicken meals", "category": "COOKED_FOOD", "quantity": "40.00", "unit": "PIECES",
  "expiry_date": "2026-12-02", "availability_start": "2026-11-28", "availability_end": "2026-12-01",
  "notes": "Packed in boxes of 10", "handling": { "refrigerated": true, "sealed_packaging": null, "fits_passenger_car": true },
  "pickup_address_text": "12 Rainbow St, Amman", "pickup_latitude": 31.9515, "pickup_longitude": 35.9239,
  "collection_windows": [ { "id": "aa01…", "date": "2026-11-29", "start_time": "10:00", "end_time": "12:00" },
                          { "id": "aa02…", "date": "2026-11-30", "start_time": "16:00", "end_time": "18:30" } ],
  "photos": [ { "id": "p1…", "url": "/api/v1/offers/5d1f…/photos/p1…/file" } ],
  "pending_proposals_count": 0, "match_id": null, "ai_source_id": null,
  "allowed_actions": ["EDIT", "CANCEL", "ADD_PHOTO", "REMOVE_PHOTO"],
  "created_at": "2026-11-28T08:00:00Z", "updated_at": "2026-11-28T09:12:00Z" } }
```
- `pending_proposals_count` comes from P6 (0 until 2.5).
- `match_id` comes from P9 (null until 2.5).
- `allowed_actions` is empty for administrators.

---

## 1. `POST /offers` — create (FR-DCM-01..03, T1)
**GR-02:** authenticate → role ORG → status gate Approved → org type DONATOR → (no ownership) → (no state).

**Request:**
```json
{ "client_request_id": "7c2e…", "item_name": "Rice and chicken meals", "category": "COOKED_FOOD", "quantity": "40", "unit": "PIECES",
  "expiry_date": "2026-12-02", "availability_start": "2026-11-28", "availability_end": "2026-12-01", "notes": "Packed in boxes of 10",
  "handling": { "refrigerated": true, "fits_passenger_car": true },
  "pickup_address_text": "12 Rainbow St, Amman", "pickup_latitude": 31.9515, "pickup_longitude": 35.9239,
  "collection_windows": [ { "date": "2026-11-29", "start_time": "10:00", "end_time": "12:00" } ] }
```

**Responses:**
- 201 `{offer}`: status AVAILABLE, version 1; logged CREATED (ORGANIZATION); TR1 after commit.
- 200 `{offer}`: the same `client_request_id` again (GR-08). The stored offer is returned unchanged.

**Errors:** 400 `VALIDATION_ERROR` (fields above); 403 `FORBIDDEN` (a Receiver or Volunteer Provider) or `ACCOUNT_NOT_APPROVED`.

## 2. `GET /offers/mine?status=&page=` — own offers (PFR-DCM-01)
**GR-02:** ORG, Approved, DONATOR; the caller's own offers only. Drafts never listed.

**Response 200:**
```json
{ "items": [ { "id": "5d1f…", "item_name": "Rice and chicken meals", "quantity": "40.00", "unit": "PIECES", "category": "COOKED_FOOD",
               "status": "AVAILABLE", "availability_end": "2026-12-01", "first_photo_url": null, "created_at": "2026-11-28T08:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
`status` filters on the effective status; for example `status=EXPIRED` includes stored AVAILABLE offers past their end date.

**Errors:** 400 `VALIDATION_ERROR` (`status`: `INVALID_FORMAT`; `page`: `VALUE_OUT_OF_RANGE`).

## 3. `GET /offers/{id}` — detail
**GR-02:** ORG (Approved, DONATOR) or ADMIN.
- An organization sees only its own offer; anything else → 404 `NOT_FOUND`.
- An administrator sees any non-Draft offer; a Draft → 404.

**Response 200:** `{offer}`.

## 4. `PATCH /offers/{id}` — edit (FR-DCM-04, AC-DCM-22/27/40)
**GR-02:** owner only (else 404) → target state: effective AVAILABLE, else 409 `INVALID_STATUS` with `current_status` (EXPIRED included, C2).

**Request:** `expected_version` (required) plus any of the create fields except `client_request_id`. `collection_windows`, when sent, replaces all windows; a window equal to an existing one keeps its id.

**Responses:**
- 200 `{offer, cancelled_proposals_count}`:
  - in one transaction: the edit, version + 1, an edit record (field, old, new), P2 (reason OFFER_EDITED) and the outbox rows;
  - after commit: TR3.
- 200 with `cancelled_proposals_count: 0` and nothing written: a no-op (every sent value equals the stored one).

**Errors:**
- 409 `OFFER_CHANGED` with `current_version` (stale).
- 409 `INVALID_STATUS`.
- 400 `VALIDATION_ERROR`.

## 5. `POST /offers/{id}/cancel` — cancel (FR-DCM-04, T6/T9)
**GR-02:** owner → target state: effective AVAILABLE or stored MATCHED, else 409 `INVALID_STATUS` (`current_status`).

**Request:** `{ "reason": "The event was cancelled" }`. Optional, ≤ 500 characters after trim, blank → null.

**Response 200:** `{ "offer": {…status CANCELLED…}, "cancelled_proposals_count": 2, "match_cancelled": false }`.
- **AVAILABLE:** P2 (reason OFFER_CANCELLED) in the same transaction.
- **MATCHED:** P4 (actor donor, the reason) in the same transaction; the charity gets `MATCHED_OFFER_CANCELLED` with the reason.

**Errors:** 400 `VALIDATION_ERROR` (`reason`: `LENGTH_INVALID`); 409 `INVALID_STATUS`.

## 6. `POST /offers/{id}/photos` — add a photo (FR-DCM-07)
**GR-02:** owner → effective AVAILABLE (else 409 `INVALID_STATUS`).

**Request:** multipart, part `file`, JPG/PNG by content, ≤ 5 MB (GR-12).

**Response 201:** `{ "photo": { "id": "p1…", "url": "/api/v1/offers/{id}/photos/p1…/file" } }`. Edit record PHOTO_ADDED; version unchanged; proposals untouched.

**Errors:** 409 `PHOTO_LIMIT_REACHED` (already 5); 413 `FILE_TOO_LARGE`; 415 `FILE_TYPE_NOT_ALLOWED`; 400 `VALIDATION_ERROR` (`file`: `FIELD_REQUIRED`).

## 7. `DELETE /offers/{id}/photos/{photoId}` — remove a photo
**GR-02:** owner; the photo must belong to the offer and be active (else 404) → effective AVAILABLE.

**Response:** 204. The row is kept with `removed_at` (GR-11); edit record PHOTO_REMOVED.

## 8. `GET /offers/{id}/photos/{photoId}/file` — photo (PFR-DCM-02)
**GR-02:** ORG (DONATOR or RECEIVER, Approved) or ADMIN.
- **Allowed:** the owner; an administrator (non-Draft); a Receiver if the offer is effectively AVAILABLE and the owner Approved, or the Receiver is involved (P7).
- Anyone else, or a removed photo → 404.

**Response 200:** the image bytes with their stored content type.

## 9. `GET /offers/{id}/history` — status and edit history (PFR-DCM-01)
**GR-02:** owner or ADMIN (non-Draft); else 404.

**Response 200:**
```json
{ "status_history": [ { "event": "CANCELLED", "from_status": "AVAILABLE", "to_status": "CANCELLED", "actor_type": "ORGANIZATION",
                        "actor_name": "مطعم الياسمين", "reason": "The event was cancelled", "cancel_reason": null, "at": "2026-11-28T10:00:00Z" },
                      { "event": "CREATED", "from_status": null, "to_status": "AVAILABLE", "actor_type": "ORGANIZATION", "actor_name": "مطعم الياسمين",
                        "reason": null, "cancel_reason": null, "at": "2026-11-28T08:00:00Z" } ],
  "edit_history": [ { "at": "2026-11-28T09:12:00Z", "actor_type": "ORGANIZATION", "actor_name": "مطعم الياسمين",
                      "changes": [ { "field": "quantity", "old_value": "40.00", "new_value": "35.00" } ] },
                    { "at": "2026-11-28T09:20:00Z", "actor_type": "ORGANIZATION", "actor_name": "مطعم الياسمين",
                      "changes": [ { "field": "photo", "old_value": null, "new_value": "p1…" } ] } ] }
```
- Both lists are newest first.
- Window changes appear as the field `collection_windows`, with the whole list before and after as text (`2026-11-29 10:00–12:00; …`).
- Photo changes appear as the field `photo` (old = removed id, new = added id).

---

## Internal API (other modules; inside the caller's transaction)
```python
from app.modules.dcm import transitions as T, rules

rules.validate_offer_for_publish(session, data: dict, today: date) -> dict   # raises AppError VALIDATION_ERROR (2.3 confirmDraft)
rules.effective_status(offer, today) -> str
rules.is_matchable(offer, owner, today) -> bool          # AVAILABLE, end not passed, owner Approved (FR-DCM-06)
rules.active_offer_clause(today)                         # the same as a SQL condition (2.5)
rules.offer_visibility(session, viewer, offer, today) -> "PICKUP" | "PUBLIC" | "NONE"   # PFR-DCM-02
rules.offer_public_out(offer) -> dict                    # OfferPublic (2.5 browse)

T.create_draft(session, owner_id, data, ai_source_id) -> Offer          # T2, not logged
T.confirm_draft(session, owner, offer_id, data, expected_version) -> Offer   # T3 (validate_offer_for_publish), logged
T.delete_draft(session, owner, offer_id) -> None                        # T4, not logged
T.mark_matched(session, offer_id, actor_id) -> bool                     # T5 conditional AVAILABLE→MATCHED (False = lost the race)
T.mark_collected(session, offer_id, actor_id) -> None                   # T8
T.mark_under_review(session, offer_id, actor_type, actor_id, reason) -> None  # T10/T12 (ADMIN needs a reason)
T.mark_completed(session, offer_id, actor_type, actor_id, reason) -> None     # T11/T13 (ADMIN needs a reason)
T.cancel_under_review(session, offer_id, admin_id, reason) -> None      # T14
# Any other move raises AppError INVALID_STATUS (current_status).
```
