# API contract — Module 2.5 AIDM (AI-Powered Donation Matching)

**Sources:**
- DR §2.5 (FR-AIDM-01…07, PFR-AIDM-01…05, BR-AIDM-30), Part I §6.
- openapi.yaml v1.1: Matching tag and its schemas (`MatchSummary`, `MatchDetail`, `MatchAdminDetail`, `MatchingSettings`, `BrowseOffer`).
- SD v1.2 §7.4–7.5, §9.2, §12.
- Brief: [2.5-aidm.md](../plan/modules/2.5-aidm.md) (C1–C18, Q-26).

**Conventions (GR-04, [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps, dates `YYYY-MM-DD`, times `HH:MM` (Asia/Amman).
- Lists: `page` from 1, `page_size` 20.
- **Quantities are decimal strings.** Score and components are JSON numbers (score 2 dp, components 4 dp).

**Errors every authenticated endpoint can return:** 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`, 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`.

## Enumerations
| Name | Values |
|---|---|
| `status` (effective, C7) | `PENDING`, `DONOR_ACCEPTED`, `RECEIVER_ACCEPTED` (open), `CONFIRMED`, `COMPLETED`, `REJECTED`, `EXPIRED`, `CANCELLED` |
| `cancel_reason` | `OFFER_EDITED`, `OFFER_CANCELLED`, `OFFER_EXPIRED`, `REQUEST_EDITED`, `REQUEST_CLOSED`, `REQUEST_EXPIRED`, `ACCOUNT_RESTRICTED`, `COMPETING_OFFER_MATCHED`, `REQUEST_FULLY_COVERED`, `COLLECTION_WINDOW_ENDED`, `CANCELLED_BY_DONOR`, `CANCELLED_BY_ADMIN` |
| `quantity_fit` | `PARTIAL`, `FULL`, `OVERSIZED`, `DIFFERENT_UNIT` |
| `suitability_source` | `AI`, `CATEGORY_ONLY`, `FALLBACK` |
| `my_side` | `DONOR`, `RECEIVER` |
| inbox `filter` | `NEEDS_RESPONSE` (default), `WAITING`, `CONFIRMED`, `CLOSED` (C9) |
| `closes_because` | `EXPIRY`, `WINDOWS` (C7) |
| explanation `source` | `AI`, `TEMPLATE` |
| status-log `event` | `PROPOSED`, `DONOR_ACCEPTED`, `RECEIVER_ACCEPTED`, `CONFIRMED`, `REJECTED`, `EXPIRED`, `CANCELLED`, `COMPLETED` |

## GR-02 per endpoint
| Endpoint | Role | Org type (else `FORBIDDEN`) | Ownership (else `NOT_FOUND`) | State |
|---|---|---|---|---|
| `GET /matches/inbox` | ORG, Approved | DONATOR, RECEIVER | own (donor_id / receiver_id in the query) | — |
| `GET /offers/{id}/matches` | ORG, Approved | DONATOR | offer owner | — |
| `GET /requests/{id}/matches` | ORG, Approved | RECEIVER | request owner | — |
| `GET /matches/{id}` | ORG, Approved | DONATOR, RECEIVER | donor or receiver of the match | — |
| `POST /matches/{id}/accept` | ORG, Approved | DONATOR, RECEIVER | donor or receiver | open (`INVALID_STATUS`), not yet accepted by me (`ALREADY_RESPONDED`) |
| `POST /matches/{id}/reject` | ORG, Approved | DONATOR, RECEIVER | donor or receiver | open (`INVALID_STATUS`), not accepted by me (`ALREADY_RESPONDED`) |
| `GET /browse/offers[/{id}]` | ORG, Approved | RECEIVER | — (detail: effectively Available offer of an Approved donor, else `NOT_FOUND`) | — |
| `GET/PUT /admin/matching-settings`, `GET …/history` | ADMIN | — | — | PUT: `SETTINGS_CHANGED` |
| `GET /admin/matches[/{id}]` | ADMIN | — | — | — |

## Match summary (lists)
```json
{ "id": "m1…", "status": "PENDING", "my_side": "DONOR", "needs_my_response": true,
  "score": 72.5, "quantity_fit": "PARTIAL",
  "offer":   { "id": "o1…", "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "20.00", "unit": "KG" },
  "request": { "id": "r1…", "item_name": "Rice", "category": "PACKAGED_FOOD", "remaining_quantity": "30.00",
               "unit": "KG", "urgency": "HIGH", "needed_by": "2026-12-05" },
  "counterparty": { "id": "a2…", "name": "Hope Charity" },
  "expires_at": "2026-11-30T09:00:00Z", "closes_at": "2026-11-30T09:00:00Z", "closes_because": "EXPIRY",
  "time_left_seconds": 86400, "created_at": "2026-11-29T09:00:00Z" }
```
`closes_at` / `closes_because` / `time_left_seconds` are `null` once the match is not open. Lists: `{ "items": [...], "page": 1, "page_size": 20, "total": 3 }`.

- **Inbox** (C9): `NEEDS_RESPONSE` soonest `closes_at` first; others newest first.
- **Per offer / per request** (C10, FR-AIDM-03): score desc; ties per offer: earlier `needed_by` (none last), earlier request `created_at`, id; per request: earlier offer `created_at`, id.

## Match detail — `GET /matches/{id}` → `{ "match": MatchDetail }`
```json
{ "match": {
  "id": "m1…", "status": "DONOR_ACCEPTED", "my_side": "RECEIVER", "score": 72.5,
  "components": { "suitability": 1.0, "quantity": 0.6667, "location": 0.75, "availability": 1.0, "urgency": 0.5 },
  "weights": { "suitability": 30, "quantity": 20, "location": 20, "availability": 15, "urgency": 15 },
  "quantity_fit": "PARTIAL", "suitability_source": "AI",
  "current_fit": { "remaining_quantity": "30.00", "would_count": "20.00" },
  "explanation": { "source": "TEMPLATE", "text_en": null, "text_ar": null,
                   "template_params": { "score": 72.5, "quantity_fit": "PARTIAL", "suitability_source": "AI",
                                        "points": { "suitability": 30.0, "quantity": 13.33, "location": 15.0, "availability": 15.0, "urgency": 7.5 } } },
  "approx_distance_km": 5,
  "offer": { "…": "OfferPublic (2.2)" }, "request": { "…": "RequestPublic (2.4)" },
  "counterparty": { "id": "a1…", "name": "Fresh Market", "org_type": "DONATOR", "kind": null, "description": "…",
                    "logo_url": null, "tags": [ { "code": "VERIFIED", "group": "QUALITY", "name_en": "Verified", "name_ar": "موثّقة", "icon": "verified" } ],
                    "rating": null },
  "counterparty_location": null,
  "can_accept": true, "can_reject": true,
  "cancel_reason": null, "reject_reason": null,
  "expires_at": "2026-11-30T09:00:00Z", "closes_at": "2026-11-30T09:00:00Z", "time_left_seconds": 86400,
  "confirmed_at": null, "counted_quantity": null,
  "status_history": [ { "event": "PROPOSED", "from_status": null, "to_status": "PENDING", "actor_type": "SYSTEM",
                        "actor_name": "System", "reason": null, "cancel_reason": null, "at": "2026-11-29T09:00:00Z" } ],
  "created_at": "2026-11-29T09:00:00Z" } }
```
- `explanation`: AI texts when validated (C5), else `source: TEMPLATE` and the app writes the text in the viewer's language from `template_params`. The app shows `text_ar` or `text_en` by app language.
- `approx_distance_km`: whole km, `0` = "less than 1 km" (C6).
- `counterparty_location` (`{ "address_text", "latitude", "longitude" }`): **only** when CONFIRMED or COMPLETED — the donor gets the request's address, the charity the offer's pickup. Before that never an address, pin or contact (PFR-AIDM-01).
- `can_accept` / `can_reject`: effectively open and my side has not accepted.
- `current_fit` (display only): the request's remaining now and what would count (same unit: min(offer, remaining); different: `"0.00"`).

## Accept — `POST /matches/{id}/accept` (no body)
200 →
```json
{ "match": { "…": "MatchDetail" }, "confirmed": true, "counted_quantity": "20.00", "remaining_quantity": "10.00",
  "request_status": "OPEN", "cancelled_competing_count": 1 }
```
First acceptance: `confirmed: false` (only `match` and `confirmed`); the other party gets `MATCH_ACCEPTED_BY_OTHER`.
Second acceptance (FR-AIDM-07, one transaction): offer `MATCHED`, I2 counted from current values, match `CONFIRMED` (+ `confirmed_at`, `counted_quantity`), other open proposals of the offer `CANCELLED/COMPETING_OFFER_MATCHED`, and if remaining is 0 the request's `CANCELLED/REQUEST_FULLY_COVERED`; both get `MATCH_CONFIRMED`, the competitors' parties `MATCH_CANCELLED_COMPETING`; remaining > 0 → TR7.

| Error | When |
|---|---|
| 404 `NOT_FOUND` | not a party |
| 409 `INVALID_STATUS` + `current_status` | not effectively open |
| 409 `ALREADY_RESPONDED` | my side already accepted |
| 409 `COUNTERPARTY_UNAVAILABLE` | the other account is not Approved |
| 409 `OFFER_UNAVAILABLE` | offer not effectively Available |
| 409 `REQUEST_UNAVAILABLE` | request not effectively Open, or same-unit remaining 0 |
Any error leaves everything unchanged (AC-AIDM-119).

## Reject — `POST /matches/{id}/reject`
Body `{ "reason": "Too far for us" }` (optional; trimmed; ≤ 500, blank → null). 200 → `{ "match": MatchDetail }` with `status: REJECTED`, `reject_reason`. The pair is blocked; no offer/request status changes; the other party gets `MATCH_REJECTED` (+reason).
Errors: 400 `VALIDATION_ERROR` (`reason` `LENGTH_INVALID`), 404, 409 `INVALID_STATUS`, 409 `ALREADY_RESPONDED`.

## Browse — `GET /browse/offers?category=&page=`
```json
{ "items": [ { "id": "o1…", "item_name": "Rice", "category": "PACKAGED_FOOD", "quantity": "20.00", "unit": "KG",
               "expiry_date": "2027-01-01", "availability_end": "2026-12-10", "approx_distance_km": 5,
               "donor": { "id": "a1…", "name": "Fresh Market", "tags": [ { "code": "VERIFIED", "…": "…" } ], "rating": null },
               "has_proposal_with_me": false, "created_at": "2026-11-29T08:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1, "featured": [] }
```
Effectively Available offers of Approved donors, newest first (C17). `approx_distance_km` from my profile pin (null if I have none).
`GET /browse/offers/{id}` → `{ "offer": OfferPublic, "donor": PublicOrganization, "approx_distance_km": 5, "my_match_id": null }`. Not browsable → 404.
Errors: 400 (`category` `INVALID_FORMAT`), 403 `FORBIDDEN` (not a Receiver), 404.

## Matching settings (administrators)
`GET /admin/matching-settings` →
```json
{ "settings": { "weights": { "suitability": 30, "quantity": 20, "location": 20, "availability": 15, "urgency": 15 },
  "near_distance_km": 10, "max_distance_km": 50, "min_handoff_minutes": 30, "min_score": 50,
  "response_window_hours": 24, "version": 1, "updated_at": "2026-11-21T00:00:00Z" } }
```
`PUT /admin/matching-settings` body = the same fields without `version`/`updated_at`, plus `expected_version`. 200 → `{ "settings": … }` (version + 1). Each changed field → one `matching_setting_log` row (old, new); one `AdminActionLog` (`MATCHING_SETTINGS_CHANGED`). No change → nothing written, same version. Applies to runs that start afterwards and new proposals only.

| Error | When |
|---|---|
| 400 `VALIDATION_ERROR`, field `weights` `WEIGHTS_TOTAL_INVALID` | weights not totalling 100 |
| 400, field `near_distance_km` `DISTANCE_ORDER_INVALID` | near ≥ max |
| 400, field `<name>` `VALUE_OUT_OF_RANGE` | outside Part I §6 (weights 0–100 each, near 1–100, max 2–200, overlap 5–240, min score 1–100, window 1–168) |
| 400, field `<name>` `FIELD_REQUIRED` / `INVALID_FORMAT` | missing / not a whole number |
| 409 `SETTINGS_CHANGED` + `current_version` | stale `expected_version` |

`GET /admin/matching-settings/history?page=` → `SettingChange` items newest first: `{ "change_id", "at", "actor_name", "version_after", "changes": [ { "field", "old_value", "new_value" } ] }` (values as strings).

## Administrator reads
`GET /admin/matches?status=&account_id=&offer_id=&request_id=&page=` → MatchSummary items (newest first) with `my_side` = `DONOR` and `counterparty` = the receiver (admin view; the app shows both names from the detail).
`GET /admin/matches/{id}` →
```json
{ "match": { "…": "MatchDetail (can_accept/can_reject false, counterparty_location null)" },
  "donor": { "id": "a1…", "name": "Fresh Market" }, "receiver": { "id": "a2…", "name": "Hope Charity" },
  "offer_pickup": { "address_text": "…", "latitude": 31.95, "longitude": 35.91 },
  "request_address": { "address_text": "…", "latitude": 31.99, "longitude": 35.88 },
  "ai_reason": "Both are rice.", "suitability_source": "AI", "explanation_source": "TEMPLATE",
  "min_score_used": 50, "distance_km": 5.12, "offer_version_used": 1, "request_version_used": 2,
  "best_overlap": { "date": "2026-12-01", "start_time": "10:00", "end_time": "12:00", "minutes": 120 },
  "viable_until": "2026-12-01T10:00:00Z", "run_id": "run…" }
```
No accept, reject or cancel for administrators (PFR-AIDM-05). Errors: 403 for organizations, 404.

## Internal functions (no HTTP; in the caller's transaction, brief §9)
P1 `cancel_open_for_account` → `COUNTERPARTY_UNAVAILABLE` to counterparties · P2/P3 `cancel_open_for_offer/request(reason)` → `PROPOSAL_CANCELLED` (+reason) · P4 `cancel_confirmed_match_for_offer` → `MATCHED_OFFER_CANCELLED` (+reason) to the charity, I3, TR6 · P5 `complete_confirmed_match` → I4 · P6 counts · P7 `is_involved` · P8 queue runs · P9 `confirmed_match_for_offer`, `read_match_for_parties`.

## Notifications
| Event | To | Target |
|---|---|---|
| `MATCH_PROPOSED` `{count}` | each account with new proposals in a run (one per run) | `MATCHES` |
| `MATCH_ACCEPTED_BY_OTHER` | the other party | `MATCH` |
| `MATCH_CONFIRMED` | both | `MATCH` |
| `MATCH_REJECTED` `{reason}` | the other party | `MATCH` |
| `MATCH_EXPIRED`, `MATCH_CANCELLED_WINDOW_ENDED` | both | `MATCH` |
| `MATCH_CANCELLED_COMPETING` `{reason}` | both parties of each cancelled competitor | `MATCH` |
| `PROPOSAL_CANCELLED` `{reason}`, `COUNTERPARTY_UNAVAILABLE`, `MATCHED_OFFER_CANCELLED` `{reason}` | per P1–P4 | `MATCH` |
