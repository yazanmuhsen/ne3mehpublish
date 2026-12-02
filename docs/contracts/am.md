# API contract — Module 2.11 AM (Administrative Management)

**Sources:** DR §2.11 (FR-AM-01…06), Part I §6, D-26, D-27, A-09, §2.8; openapi v1.1 (Administration); SD v1.2 §6, §7.8; brief [2.11-am.md](../plan/modules/2.11-am.md) (C1–C8).
Conventions as in [dcc.md](dcc.md). Every endpoint here: role ADMIN (organizations → 403).

## Dashboard — `GET /admin/dashboard`
```json
{ "dashboard": { "pending_registrations": 3, "pending_change_requests": 1, "unresolved_reports": 2, "pending_tag_recommendations": 1,
  "active_donations": 7,
  "under_review_donations": [ { "id": "…", "item_name": "Blankets", "under_review_age_hours": 144, "highlight": true, "…": "DonationSummary" } ],
  "recent_actions": [ { "id": "…", "admin_name": "Ne3meh Admin", "action": "PLACEMENT_CREATED", "target_type": "placement", "target_id": "…",
                        "reason": null, "created_at": "…" } ] } }
```

## Organization search — `GET /admin/accounts?q=خير&org_type=RECEIVER&category=CHARITY&status=APPROVED&page=1`
`q`: the name contains it, case-insensitive. The response is unchanged from 2.1.

## Report queue
- `GET /admin/reports?type=&status=&page=`: newest first.
- `GET /admin/reports/{id}` → `{ "report": ProblemReport, "review": Review | null }`. `ProblemReport` now has `notes: [{id, admin_name, body, created_at}]` and `status_history`.
- `POST /admin/reports/{id}/notes` `{ "body": "Called the donor; waiting for photos." }` → 201 `{ "report": … }`. Errors: 400 `body` `FIELD_REQUIRED` / `LENGTH_INVALID` (1–1000); 404.
- `POST /admin/reports/{id}/investigate` → 200: OPEN → UNDER_INVESTIGATION. Otherwise 409 `INVALID_STATUS` + `current_status`.
- `POST /admin/reports/{id}/resolve` `{ "resolution_text": "The donor will deliver tomorrow." }` → 200.
  - OPEN / UNDER_INVESTIGATION → RESOLVED.
  - REPORT_RESOLVED goes to the reporter and the other party (DONATION: the party that is not the reporter; REVIEW: the review's author).
  - Errors: 400 `resolution_text` `FIELD_REQUIRED` / `LENGTH_INVALID`; 409 `INVALID_STATUS`.

AdminActionLog rows: `REPORT_NOTE_ADDED`, `REPORT_INVESTIGATING`, `REPORT_RESOLVED` (target_type `report`).

## Action log — `GET /admin/action-log?admin_id=&action=&target_type=&target_id=&from=&to=&page=`
→ `{ items: [AdminAction], page, page_size: 20, total }`, newest first. `from`/`to` are inclusive Amman dates (to < from → 400 `to` `VALUE_OUT_OF_RANGE`).

## Monitoring — `GET /admin/monitoring?from=2026-11-01&to=2026-11-30`
```json
{ "monitoring": { "from": "2026-11-01", "to": "2026-11-30", "accounts_active": 9,
  "new_registrations": [ { "category": "BUSINESS", "count": 2 }, { "category": "CHARITY", "count": 1 } ],
  "offers_created": 14, "requests_created": 6, "donations_confirmed": 5, "donations_completed": 3, "completion_rate": 0.6 } }
```
Errors: 400 `from` / `to` `FIELD_REQUIRED`, `to` `VALUE_OUT_OF_RANGE`.

## Settings — `GET /admin/settings` · `PUT /admin/settings` · `GET /admin/settings/history`
```json
{ "settings": { "lockout_minutes": 15, "reset_link_minutes": 60, "collection_reminder_first_hours": 24, "collection_reminder_second_hours": 2,
  "confirmation_reminder_hours": 24, "under_review_limit_hours": 48, "no_confirmation_after_agreed_hours": 48, "no_arrangement_limit_hours": 168,
  "under_review_highlight_days": 5, "top_contributors_n": 10,
  "ranking_weights": { "completed": 30, "estimated_kg": 30, "consistency": 20, "rating": 20 },
  "max_active_placements": 5, "tag_reassessment_schedule": "MONTHLY", "version": 1, "updated_at": "…" } }
```
- PUT carries the same fields plus `expected_version` → 200 `{ "settings": … }`.
- A stale version → 409 `SETTINGS_CHANGED` + `current_version`.
- 400:
  - `VALUE_OUT_OF_RANGE` on the field (§6 ranges);
  - `ranking_weights` `WEIGHTS_TOTAL_INVALID`;
  - `under_review_limit_hours` `VALUE_OUT_OF_RANGE` when it is not above `confirmation_reminder_hours`;
  - `tag_reassessment_schedule` `INVALID_FORMAT`.
- A no-op keeps the version.
- History → `{ items: [ { change_id, at, actor_name, version_after, changes: [ { field, old_value, new_value } ] } ], page, page_size, total }`, newest first.
- Handoff timer settings apply to donations confirmed afterwards (C7).
