# API contract — Module 2.3 AIDIE (AI-Powered Donation Information Extraction)

**Sources:**
- DR Part I §5, GR-16, §2.3 (FR-AIDIE-01..06, PFR-AIDIE-01, BR-AIDIE-03/04/06).
- openapi.yaml v1.1: `/ai-extractions*`, `/drafts*`, schemas `Extraction`, `Draft`, `DraftPatch`.
- SD v1.2 §7.2, §11.2–11.4, ED-21.
- Brief: [2.3-aidie.md](../plan/modules/2.3-aidie.md) (C1–C7, Q-23..Q-25).

**Conventions (GR-04, [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps, dates `YYYY-MM-DD`, times `HH:MM`.
- Lists: `page` from 1, `page_size` 20, newest first.
- **Quantities are decimal strings** in responses; requests accept a string or a number (C1).
- Categories and units are the 2.2 lists.

**GR-02 for every endpoint:** ORG → Approved → DONATOR (else 403 `FORBIDDEN`; administrators too — they never see descriptions, extractions or Drafts) → owner (else 404 `NOT_FOUND`) → state (409 `INVALID_STATUS` with `current_status`).

**Errors every endpoint can return:** 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` / `ACCOUNT_NOT_APPROVED` / `FORBIDDEN`, 500 `SERVER_ERROR`.

## Enumerations
| Name | Values |
|---|---|
| Extraction `status` | `PROCESSING`, `COMPLETED`, `NO_ITEMS`, `FAILED` |
| `failure_code` | `AI_UNAVAILABLE`, `AI_TIMEOUT`, `AI_RESPONSE_INVALID`, `SAVE_FAILED`, `INTERRUPTED` (null unless FAILED) |
| Field hint | `AI_FILLED` (filled by the AI; "Suggested by AI" until changed), `NOT_STATED`, `AMBIGUOUS` (C3) |

## Extraction object
```json
{ "id": "e1…", "status": "COMPLETED", "failure_code": null, "attempts": 1, "more_items_found": false,
  "drafts_count": 2, "created_at": "2026-11-29T09:00:00Z", "updated_at": "2026-11-29T09:00:03Z" }
```

## Draft object (owner only)
The 2.2 offer fields (any may be null), plus:
```json
{ "draft": {
  "id": "d1…", "status": "DRAFT", "origin": "AI", "version": 1, "ai_source_id": "e1…", "position": 1,
  "item_name": "rice", "category": "PACKAGED_FOOD", "quantity": "20.00", "unit": "KG", "expiry_date": null,
  "availability_start": null, "availability_end": null, "notes": null,
  "pickup_address_text": null, "pickup_latitude": null, "pickup_longitude": null,
  "handling": { "refrigerated": null, "sealed_packaging": null, "fits_passenger_car": null },
  "collection_windows": [],
  "field_hints": { "item_name": "AI_FILLED", "quantity": "AI_FILLED", "unit": "AI_FILLED", "category": "AI_FILLED",
                   "expiry_date": "NOT_STATED", "notes": "NOT_STATED" },
  "created_at": "…", "updated_at": "…" } }
```
- `field_hints` covers only the six AI fields. A field the donor changes loses its hint (the "Suggested by AI" mark goes; an empty field then shows no question once filled).
- The list item (§6) carries `incomplete` = the 2.2 creation rules would refuse the Draft now (the app shows "needs details").

---

## 1. `POST /ai-extractions` — submit (FR-AIDIE-01, PFR-AIDIE-01)
**Request:** `{ "client_request_id": "…", "description": "20 kg rice and 3 boxes of milk expiring 2026-12-01" }`

**Responses:**
- 202 `{extraction}`: PROCESSING, attempts 1. The description is stored verbatim and never changes. The worker continues if the app closes.
- 200 `{extraction}`: a repeat `client_request_id` returns the stored extraction (GR-08).

**Errors:** 400 `VALIDATION_ERROR` with `fields`:
- `description: DESCRIPTION_REQUIRED` (missing, empty or spaces only);
- `description: DESCRIPTION_TOO_LONG` (over 1000 characters) (C2).

## 2. `GET /ai-extractions?status=&page=` — Needs attention (PFR-AIDIE-01)
`status` ∈ PROCESSING / FAILED / NO_ITEMS; without it, all three. COMPLETED ones are reached through their Drafts.
```json
{ "items": [ { "id": "…", "status": "FAILED", "failure_code": "AI_TIMEOUT", "attempts": 2,
               "description_preview": "20 kg rice and 3 boxes…", "created_at": "…" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
`description_preview` is the first 100 characters.

## 3. `GET /ai-extractions/{id}` (FR-AIDIE-05)
```json
{ "extraction": {…}, "description_text": "…",
  "drafts": [ { "id": "…", "position": 1, "item_name": "rice", "quantity": "20.00", "unit": "KG", "category": "PACKAGED_FOOD" } ],
  "offers": [ { "id": "…", "item_name": "milk", "status": "AVAILABLE" } ] }
```
Drafts in position order; offers = confirmed Drafts of this extraction.

## 4. `DELETE /ai-extractions/{id}` — discard (BR-AIDIE-03)
FAILED or NO_ITEMS only → 204 (the row and its description are deleted). Otherwise 409 `INVALID_STATUS` (`current_status`).

## 5. `POST /ai-extractions/{id}/retry` — Try again (FR-AIDIE-06)
FAILED only → 202 `{extraction}` PROCESSING, `attempts` + 1, `failure_code` null. A late answer for an older attempt is ignored. Otherwise 409 `INVALID_STATUS`.

## 6. `GET /drafts?page=` — My drafts (PFR-AIDIE-01)
```json
{ "items": [ { "id": "…", "item_name": "rice", "quantity": "20.00", "unit": "KG", "category": "PACKAGED_FOOD",
               "ai_source_id": "…", "position": 1, "incomplete": true, "created_at": "…" } ],
  "page": 1, "page_size": 20, "total": 2 }
```
Newest extraction first, then position.

## 7. `GET /drafts/{id}` (FR-AIDIE-03/04)
`{ "draft": {…}, "description_text": "…", "more_items_found": false }`. A confirmed Draft is no longer a Draft → 404.

## 8. `PATCH /drafts/{id}` — save (FR-AIDIE-06)
**Request:** `DraftPatch`: `expected_version` (required) plus any offer field. Format checks only:
- item name 2–100 after trim; quantity > 0, ≤ 100000, ≤ 2 decimals, whole for PIECES/BOXES; notes ≤ 500; address ≤ 200; listed codes; lat/long ranges; 1–10 windows with end after start.

**Responses:** 200 `{draft}` (version + 1; changed AI fields lose their hint). A no-op returns the Draft unchanged.

**Errors:** 400 `VALIDATION_ERROR` (field codes as 2.2); 409 `OFFER_CHANGED` (`current_version`).

## 9. `DELETE /drafts/{id}` (PFR-AIDIE-01, FR-AIDIE-05)
**Response 200:** `{ "deleted": true, "description_deleted": true }`. The description is deleted with the last Draft only when no offer comes from the extraction.

## 10. `POST /drafts/{id}/confirm` (FR-AIDIE-03, FR-DCM-05)
**Request:** `DraftPatch` (the form's current values with `expected_version`).

**Response 200:** `{ "offer": {…AVAILABLE, same id…} }` — in one transaction: every 2.2 creation rule (`validate_offer_for_publish`), T3 (logged `CONFIRMED_FROM_DRAFT`), hints removed; TR2 (matching) after commit.

**Errors:** 400 `VALIDATION_ERROR` with the 2.2 field codes — the Draft is unchanged; 409 `OFFER_CHANGED`.

---

## Background (not endpoints)
- **Worker:** masks (BR-AIDIE-04), calls `extract` (15 s), validates (BR-AIDIE-06), saves up to 10 Drafts with hints in one transaction → COMPLETED (`DRAFTS_READY`) or NO_ITEMS (`EXTRACTION_NO_ITEMS`); provider error → FAILED (`EXTRACTION_FAILED`); save error → FAILED `SAVE_FAILED`.
- **Stuck check** every minute: PROCESSING > 2 min → FAILED `INTERRUPTED`.
- Notification target: `("EXTRACTION", id)`.

## Sent to the AI (NFR-PRIV-04)
`{instruction, categories[9], units[4], description: masked}` and nothing else. Answer: `{items: [{item_name, quantity, unit, category, expiry_date, notes, ambiguous_fields[]}]}`; anything else → FAILED `AI_RESPONSE_INVALID`.
