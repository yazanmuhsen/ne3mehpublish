# API contract — Module 2.14 ORA (Organization Recognition and Advertising)

**Sources:** DR §2.14 (FR-ORA-01…09), D-29, D-31, P1, GR-09, Part I §6; openapi v1.1 (Recognition); SD v1.2 §6.4–6.5, §7.8; brief [2.14-ora.md](../plan/modules/2.14-ora.md) (C1–C8).
Conventions as in [dcc.md](dcc.md).

## GR-02 per endpoint
| Endpoint | Role | State |
|---|---|---|
| `GET /recognition/top-contributors` | ORG Approved (any type) or ADMIN | — |
| `GET /placements/active` | ORG Approved (any type) | — |
| `GET /admin/placements` · `POST` · `GET /admin/placements/suggestions` | ADMIN | — |
| `PATCH` · `DELETE /admin/placements/{id}` | ADMIN | not ENDED / REMOVED (`INVALID_STATUS`) |

## Top contributors — `GET /recognition/top-contributors?period=MONTH&from=2026-12-01`
`period` MONTH | QUARTER | YEAR | CUSTOM (required). `from` = anchor (default today, Amman); CUSTOM needs `from` and `to`.
```json
{ "from": "2026-12-01", "to": "2026-12-01",
  "entries": [ {
    "rank": 1,
    "organization": { "id": "…", "name": "مطعم الياسمين", "org_type": "DONATOR", "kind": null, "description": "…", "logo_url": null, "tags": [], "rating": { "average": 4.5, "count": 2 } },
    "score": 86.67, "completed_donations": 3, "estimated_kg": 52.5, "consistency": 1.0, "average_rating": 4.5,
    "totals_per_unit": [ { "unit": "KG", "category": "PACKAGED_FOOD", "quantity": 45.0, "label": "VERIFIED" },
                         { "unit": "PIECES", "category": "COOKED_FOOD", "quantity": 25.0, "label": "VERIFIED" } ],
    "distinct_charities": 2 } ] }
```
- `to` is capped at today (C1).
- `score` is 0–100 (C4).
- `consistency` is 0–1.
- `average_rating` is null when there are no reviews; it counts as 0 in the score.
- At most `top_contributors_n` entries.

Errors: 400 `period` `INVALID_FORMAT`; 400 `from` / `to` `FIELD_REQUIRED` (CUSTOM); 400 `to` `VALUE_OUT_OF_RANGE` (to < from); 401; 403 (not Approved).

## Active placements — `GET /placements/active`
```json
{ "placements": [ { "id": "…", "organization": { "id": "…", "name": "مطعم الياسمين", "org_type": "DONATOR" }, "label": "FEATURED",
                    "start_date": "2026-12-01", "end_date": "2026-12-07", "active_today": true, "version": 1, "created_at": "…" } ] }
```
- Lists placements active today (not removed, start ≤ today ≤ end) whose organization is Approved now.
- Order: FEATURED first, then start date, then id.
- The same list is the browse `featured` slot (`GET /browse/offers`).

## Placements (administrators)
`GET /admin/placements?include_ended=false&page=1` → `{ items: [Placement], page, page_size: 20, total }`, newest first.
- Removed placements are never listed.
- Ended placements are listed only with `include_ended=true`.

`POST /admin/placements`
```json
{ "organization_id": "…", "label": "FEATURED", "start_date": "2026-12-01", "end_date": "2026-12-07" }
```
→ 201 `{ "placement": Placement }`.

`PATCH /admin/placements/{id}`
```json
{ "label": "SPONSORED", "start_date": "2026-12-01", "end_date": "2026-12-14", "expected_version": 1 }
```
→ 200 `{ "placement": Placement }`. The organization cannot change. A no-op keeps the version.

`DELETE /admin/placements/{id}` → 204 (a soft remove).

| Error | When |
|---|---|
| 400 `organization_id` `FIELD_REQUIRED` | create without it |
| 400 `organization_id` `VALUE_OUT_OF_RANGE` | FEATURED for a non-Donator |
| 400 `start_date` `VALUE_OUT_OF_RANGE` | before today (create, or changed on edit) |
| 400 `end_date` `VALUE_OUT_OF_RANGE` | before `start_date` |
| 400 `expected_version` `FIELD_REQUIRED` | edit without it |
| 404 | unknown organization / placement |
| 409 `INVALID_STATUS` + `current_status` | the organization is not Approved; the placement is `ENDED` or `REMOVED` |
| 409 `LIMIT_REACHED` | some day of the range would have more than `max_active_placements` (default 5) |
| 409 `PLACEMENT_CHANGED` + `current_version` | stale `expected_version` |

Each write: one AdminActionLog row (`PLACEMENT_CREATED` / `PLACEMENT_UPDATED` / `PLACEMENT_REMOVED`, with old and new values on edit).

## Suggestions — `GET /admin/placements/suggestions`
`{ "entries": [RankingEntry] }`: the top N of the previous calendar month (Amman).
