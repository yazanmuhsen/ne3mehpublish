# API contract — Module 2.9 DHT (Donation History and Tracking)

**Sources:** DR §2.9; openapi v1.1 `GET /donations`, `GET /donations/{id}`; brief [2.9-dht.md](../plan/modules/2.9-dht.md) (C1–C7).
Conventions as in [dcc.md](dcc.md).

## `GET /donations`
| Parameter | Values | Notes |
|---|---|---|
| `view` | `ACTIVE` (default), `COMPLETED`, `CANCELLED` | C1 |
| `category` | one of the 9 categories | |
| `offer_status` | an offer status | stored status |
| `from`, `to` | `YYYY-MM-DD` | Asia/Amman date of `confirmed_at`, inclusive; `from` > `to` → 400 `to` `VALUE_OUT_OF_RANGE` |
| `sort` | `confirmed_at_desc` (default), `confirmed_at_asc` | ties by id |
| `account_id` | UUID | administrators only: donations where the account is donor or charity |
| `under_review` | `true` | administrators only (2.7) |
| `page` | ≥ 1 | 20 per page |

All filters combine (AND). Organizations always get only their own donations (FR-DHT-05); administrators get all.

→ 200
```json
{ "items": [ { "id": "m1…", "view": "COMPLETED", "offer_status": "COMPLETED", "match_status": "COMPLETED", "item_name": "Milk",
               "category": "PACKAGED_FOOD", "offer_quantity": "10.00", "unit": "BOXES",
               "counterparty": { "id": "a2…", "name": "Al-Khair Charity" }, "confirmed_at": "2026-11-21T09:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
Errors: 400 `VALIDATION_ERROR` (bad view, category, date or sort → `INVALID_FORMAT`; reversed range), 403 for Volunteer Providers.

## `GET /donations/{id}` — the detail (FR-DHT-03)
The donation page from [dcc.md](dcc.md) / [thc.md](thc.md): item, `offer_quantity` / `counted_quantity` / `received_quantity`, `donor` / `receiver` names, `confirmed_at`, arrangement, `offer_status` / `match_status`, confirmations, outcome, and `timeline` (newest first):

```json
"timeline": [ { "at": "…", "source": "OUTCOME", "event": "COMPLETED", "actor_name": "Al-Khair Charity", "detail": null },
              { "at": "…", "source": "CONFIRMATION", "event": "RECEIVED", "actor_name": "Al-Khair Charity", "detail": "One box was damaged." },
              { "at": "…", "source": "OFFER", "event": "COLLECTED", "actor_name": "Jasmine Restaurant", "detail": null },
              { "at": "…", "source": "ARRANGEMENT", "event": "AGREED", "actor_name": "Al-Khair Charity", "detail": null },
              { "at": "…", "source": "MATCH", "event": "CONFIRMED", "actor_name": "Jasmine Restaurant", "detail": null },
              { "at": "…", "source": "MATCH", "event": "PROPOSED", "actor_name": "System", "detail": null } ]
```
`source`: `MATCH` (every match log entry), `OFFER` (offer log from confirmation on), `ARRANGEMENT`, `CONFIRMATION`, `OUTCOME`. Messages are read separately (GR-16).
Not a party → 404; an unconfirmed proposal → 404 (not a donation).
