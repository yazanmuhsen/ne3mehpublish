# API contract — Module 2.10 ITR (Impact Tracking and Reporting)

**Sources:** DR §2.10, D-15, D-32, D-33, D-42, A-09, A-10; openapi v1.1 Impact tag; SD v1.2 §7.8, §12.3; brief [2.10-itr.md](../plan/modules/2.10-itr.md) (C1–C8).
Conventions as in [dcc.md](dcc.md). Quantities and figures are decimal strings; the completion rate is a number 0–1.

## GR-02
| Endpoint | Role / type | Notes |
|---|---|---|
| `GET /impact/me?from&to` | ORG (DONATOR, RECEIVER) | own donations as donor or charity |
| `GET /admin/impact/overview?from&to` | ADMIN | |
| `POST /impact-reports`, `GET /impact-reports`, `GET /impact-reports/{id}`, `GET …/file` | ORG (DONATOR, RECEIVER) or ADMIN | own reports only (else 404) |
| `GET|POST /admin/impact-factors` | ADMIN | |

## `GET /impact/me?from=2026-10-01&to=2026-10-31` → `{ "impact": ImpactSummary }`
```json
{ "impact": {
  "from": "2026-10-01", "to": "2026-10-31",
  "donations_confirmed": 4, "donations_completed": 3, "donations_cancelled": 1,
  "verified_totals": [ { "unit": "KG", "category": "PACKAGED_FOOD", "quantity": "38.00", "label": "VERIFIED" },
                       { "unit": "BOXES", "category": "PACKAGED_FOOD", "quantity": "9.00", "label": "VERIFIED" } ],
  "estimates": [ { "metric": "MEALS", "category": null, "value": "76.00", "unit": "meals", "label": "ESTIMATED",
                   "formula": "food kg ÷ kg per meal",
                   "factors": [ { "factor_id": "f1…", "kind": "KG_PER_MEAL", "value": "0.5", "unit": "kg/meal",
                                  "source": "Part I §6 default (A-10)", "effective_date": "2000-01-01" } ] } ] } }
```
`from`/`to` required (`FIELD_REQUIRED`, `INVALID_FORMAT`); `to` < `from` → 400 `to` `VALUE_OUT_OF_RANGE`.
Metrics: `MEALS`, `FOOD_WASTE_AVOIDED` (per food category), `CO2_AVOIDED` (per food category), `ESTIMATED_KG` (per category, pieces/boxes). Only produced where the needed factors exist (C4).

## `GET /admin/impact/overview?from&to` → `{ "overview": PlatformOverview }`
```json
{ "overview": { "from": "…", "to": "…",
  "accounts_by_type_and_status": [ { "org_type": "DONATOR", "status": "APPROVED", "count": 12 } ],
  "available_offers": 7, "active_requests": 5, "donations_confirmed": 10, "donations_completed": 8, "completion_rate": 0.8,
  "verified_totals": [ … ], "estimates": [ … ] } }
```
`completion_rate` = of the matches confirmed in the period, the share COMPLETED; `null` when none were confirmed (A-09).

## Reports
`POST /impact-reports` `{ "client_request_id": "…", "scope": "ORGANIZATION", "from": "2026-10-01", "to": "2026-10-31", "format": "PDF" }`
→ 202 `{ "report": GeneratedReport }` with `status: PENDING` (200 with the stored one on a repeat).
| Error | When |
|---|---|
| 400 `scope` `VALUE_OUT_OF_RANGE` | an administrator asking for ORGANIZATION |
| 403 `FORBIDDEN` | an organization asking for PLATFORM |
| 400 dates / `format` | as above; `format` `PDF` or `CSV` |

`GeneratedReport`:
```json
{ "id": "r1…", "scope": "ORGANIZATION", "from": "2026-10-01", "to": "2026-10-31", "format": "PDF", "status": "READY",
  "language": "AR", "figures": { "…": "the ImpactSummary (or PlatformOverview) at generation time" },
  "factors_used": [ { "factor_id": "…", "kind": "KG_PER_MEAL", "value": "0.5", "…": "…" } ],
  "file_url": "/api/v1/impact-reports/r1…/file", "created_at": "…" }
```
`GET /impact-reports?page=` — own, newest first. `GET /impact-reports/{id}` — the stored snapshot (never recomputed, D-33).
`GET /impact-reports/{id}/file` — `application/pdf` or `text/csv; charset=utf-8`, `Content-Disposition: attachment`; 409 `INVALID_STATUS` + `current_status` until READY.

## Factors
`GET /admin/impact-factors?kind=` → `{ "items": [ImpactFactor] }` newest effective date first.
`POST /admin/impact-factors`
```json
{ "kind": "CO2_AVOIDED_PER_KG", "name": "CO₂ avoided — bread", "value": "2.5", "unit": "kg CO₂/kg", "category": "COOKED_FOOD",
  "source": "FAO 2013 food wastage footprint", "effective_date": "2026-11-01" }
```
→ 201 `{ "factor": ImpactFactor }`. Errors: 400 (`name` / `unit` / `source` `LENGTH_INVALID`, `value` `VALUE_OUT_OF_RANGE`, `category` `FIELD_REQUIRED` / `VALUE_OUT_OF_RANGE`), 409 `ALREADY_EXISTS`.
