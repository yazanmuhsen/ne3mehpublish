# API contract — Module 2.15 OQST (Organization Quality and Status Tags)

**Sources:** DR §2.15 (FR-OQST-01…07), D-30, §2.8; openapi v1.1 (Tags); SD v1.2 C-04, §6, §12.3; brief [2.15-oqst.md](../plan/modules/2.15-oqst.md) (C1–C8).
Conventions as in [dcc.md](dcc.md).

## GR-02 per endpoint
| Endpoint | Role | State |
|---|---|---|
| `GET /tags` | ORG Approved or ADMIN | — |
| `PUT /admin/tags/{code}` | ADMIN | not VERIFIED (`INVALID_STATUS` `DERIVED`) |
| `GET /admin/tag-recommendations` | ADMIN | — |
| `POST /admin/tag-recommendations/{id}/approve` · `/dismiss` | ADMIN | PENDING (`INVALID_STATUS`) |
| `POST /admin/accounts/{id}/tags/{code}/revoke` · `/re-enable` | ADMIN | not revoked / revoked (`INVALID_STATUS`) |

## Tag definitions — `GET /tags`
```json
{ "tags": [
  { "code": "VERIFIED", "group": "QUALITY", "applies_to": ["DONATOR","RECEIVER","VOLUNTEER_PROVIDER"], "name_en": "Verified", "name_ar": "موثّقة",
    "description_en": "The organization's registration was checked and approved.", "description_ar": "…", "icon": "verified",
    "mode": "DERIVED", "criteria": {}, "version": 1 },
  { "code": "HIGHLY_RATED", "group": "QUALITY", "applies_to": ["DONATOR","RECEIVER"], "name_en": "Highly Rated", "name_ar": "تقييم مرتفع",
    "icon": "star", "mode": "AUTOMATIC", "criteria": { "min_average": 4.5, "min_reviews": 5 }, "version": 1, "…": "…" },
  { "code": "PREMIUM", "group": "QUALITY", "applies_to": ["DONATOR"], "icon": "workspace_premium", "mode": "RECOMMENDED",
    "criteria": { "min_average": 4.5, "min_reviews": 10, "min_completed": 20 }, "…": "…" },
  { "code": "TOP_CONTRIBUTOR", "group": "CONTRIBUTION", "applies_to": ["DONATOR"], "icon": "emoji_events", "mode": "AUTOMATIC",
    "criteria": { "top_n": 10 }, "…": "…" } ] }
```

## Edit — `PUT /admin/tags/{code}`
```json
{ "mode": "RECOMMENDED", "criteria": { "min_average": 4.6, "min_reviews": 6 }, "expected_version": 1 }
```
→ 200 `{ "tag": Tag }`, with the version bumped (unchanged when nothing changes). The new values apply from the next reassessment.

| Error | When |
|---|---|
| 400 `<criteria key>` `FIELD_REQUIRED` / `VALUE_OUT_OF_RANGE` | missing key, unknown key, value outside the range (average 1–5, one decimal; counts 1–1000; top_n 1–50) |
| 400 `mode` `INVALID_FORMAT` | not AUTOMATIC / RECOMMENDED |
| 409 `INVALID_STATUS` `DERIVED` | VERIFIED |
| 409 `TAG_CHANGED` + `current_version` | stale version |

## Recommendations — `GET /admin/tag-recommendations?page=1`
```json
{ "items": [ { "id": "…", "tag": { "code": "PREMIUM", "group": "QUALITY", "name_en": "Premium", "name_ar": "متميّزة", "icon": "workspace_premium" },
               "organization": { "id": "…", "name": "مطعم الياسمين", "org_type": "DONATOR" }, "action": "ADD", "status": "PENDING",
               "created_at": "…" } ], "page": 1, "page_size": 20, "total": 1 }
```
The list holds PENDING recommendations, oldest first.

`POST /admin/tag-recommendations/{id}/approve` → 200 `{ "recommendation": … "status": "APPROVED" }`. ADD assigns the tag and sends TAG_ADDED; REMOVE removes it and sends TAG_REMOVED.

`POST /admin/tag-recommendations/{id}/dismiss` → 200 `{ "recommendation": … "status": "DISMISSED" }`.

Errors: 404; 409 `INVALID_STATUS` + `current_status` (not PENDING; for an ADD, the account is no longer Approved or the tag is `REVOKED`).

## Revoke / re-enable
`POST /admin/accounts/{id}/tags/{code}/revoke` `{ "reason": "Complaints under investigation." }` → 204.
`POST /admin/accounts/{id}/tags/{code}/re-enable` → 204.
| Error | When |
|---|---|
| 400 `reason` `REASON_REQUIRED` / `LENGTH_INVALID` | revoke |
| 400 `code` `VALUE_OUT_OF_RANGE` | the tag does not apply to this organization type |
| 404 | unknown organization (or an administrator) |
| 409 `INVALID_STATUS` `REVOKED` | revoke an already revoked tag |
| 409 `INVALID_STATUS` `ACTIVE` | re-enable a tag that is not revoked |

## Where tags appear (`TagRef` lists, QUALITY first)
- `GET /organizations/{id}` `tags`;
- browse / proposal `donor.tags` / `receiver.tags`;
- top donors `organization.tags`;
- `GET /admin/accounts/{id}` `active_tags`.

Only Approved organizations show tags. Verified is shown unless it is revoked.

## Reassessment (worker; no endpoint)
Every 15 minutes the worker checks the current period key (schedule `tag_reassessment_schedule`: DAILY / WEEKLY / MONTHLY). Exactly one run per key (C4). Notifications: TAG_ADDED / TAG_REMOVED `{tag_code}` → the organization.
