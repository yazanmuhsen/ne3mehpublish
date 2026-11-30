# API contract — Module 2.13 ORR (Organization Ratings and Reviews)

**Sources:** DR §2.13 (FR-ORR-01…09), D-26, D-28, §2.8; openapi v1.1 (Reviews; `/admin/reports`); SD v1.2 §6, §7.8–7.9; brief [2.13-orr.md](../plan/modules/2.13-orr.md) (C1–C10).
Conventions as in [dcc.md](dcc.md): base `/api/v1`, UUID ids, UTC timestamps, error body `{"error":{"code","message","fields"}}`, 20 per page.

## GR-02 per endpoint
| Endpoint | Role / org type | Ownership | State |
|---|---|---|---|
| `POST /donations/{id}/reviews` | ORG Approved (DONATOR, RECEIVER; others 403) | party of the donation (else 404) | offer COMPLETED (`INVALID_STATUS` + `current_status`); once per side (`ALREADY_EXISTS`) |
| `GET /organizations/{id}/reviews` | ORG Approved or ADMIN | profile visible (else 404) | — |
| `POST /reviews/{id}/reports` | ORG Approved (any type) | review VISIBLE and its profile visible (else 404) | one unresolved per reporter (`ALREADY_EXISTS`) |
| `POST /admin/reviews/{id}/keep` | ADMIN | — (404) | unresolved REVIEW report (`NO_OPEN_REPORT`); VISIBLE (`INVALID_STATUS`) |
| `POST /admin/reviews/{id}/remove` | ADMIN | — (404) | unresolved REVIEW report (`NO_OPEN_REPORT`); VISIBLE (`INVALID_STATUS`) |
| `GET /admin/reports` · `GET /admin/reports/{id}` | ADMIN | — (404) | — |

## Review — `POST /donations/{id}/reviews`
Charity → donor:
```json
{ "client_request_id": "6f0c…", "overall_rating": 5, "quality_rating": 4, "condition_rating": 5, "freshness_rating": 4,
  "quantity_matched": true, "comment": "Well packed and on time." }
```
Donor → charity:
```json
{ "client_request_id": "a1d2…", "overall_rating": 4, "communication_rating": 5, "coordination_rating": 4, "punctuality_rating": 3, "comment": null }
```
→ 201 `{ "review": Review }`; the same `client_request_id` again → 200 with the stored review.

`Review`:
```json
{ "id": "…", "donation_id": "…", "direction": "RECEIVER_REVIEWS_DONOR",
  "reviewer": { "id": "…", "name": "جمعية الخير", "org_type": "RECEIVER" },
  "reviewee": { "id": "…", "name": "مخبز السنابل", "org_type": "DONATOR" },
  "overall_rating": 5, "quality_rating": 4, "condition_rating": 5, "freshness_rating": 4, "quantity_matched": true,
  "communication_rating": null, "coordination_rating": null, "punctuality_rating": null,
  "comment": "Well packed and on time.", "visibility": "VISIBLE", "created_at": "2026-11-30T08:00:00Z" }
```
`reviewer.name` / `reviewee.name` are the current names (FR-ORR-06).

| Error | When |
|---|---|
| 400 `<rating>` `FIELD_REQUIRED` | a rating of the direction is missing; `quantity_matched` missing (charity) |
| 400 `<rating>` `VALUE_OUT_OF_RANGE` | not an integer 1–5; a rating of the other direction; `freshness_rating` on a non-food donation |
| 400 `freshness_rating` `FIELD_REQUIRED` | food donation without freshness |
| 400 `comment` `LENGTH_INVALID` | > 500 after trimming (blank → null) |
| 403 `FORBIDDEN` | Volunteer Provider |
| 404 `NOT_FOUND` | not a party / no such donation |
| 409 `INVALID_STATUS` + `current_status` | offer not COMPLETED |
| 409 `ALREADY_EXISTS` | my side already reviewed this donation (also the loser of a race) |

The donation page (`GET /donations/{id}`) lists `REVIEW` in `allowed_actions` for a party of a COMPLETED donation who has not reviewed it.

## Reviews of an organization — `GET /organizations/{id}/reviews?page=1`
```json
{ "items": [ Review, … ], "page": 1, "page_size": 20, "total": 2, "rating": { "average": 4.5, "count": 2 } }
```
- Items are the reviews where the organization is the reviewee, newest first (`created_at`, then id).
- Organizations get VISIBLE reviews only; administrators get all, with `visibility`.
- `rating` = average of `overall_rating` of the VISIBLE reviews, rounded half-up to one decimal, with the count; `null` = "No ratings yet". The same `rating` appears on `GET /organizations/{id}` (2.1) and on the 2.5 browse and proposal cards.

Errors: 401, 403 (not Approved), 404 (profile not visible).

## Report a review — `POST /reviews/{id}/reports`
```json
{ "client_request_id": "…", "reason": "The comment insults our volunteers." }
```
→ 201 `{ "report": { "id": "…", "status": "OPEN", "created_at": "…" } }`; the same `client_request_id` again → 200.
| Error | When |
|---|---|
| 400 `reason` `REASON_REQUIRED` / `LENGTH_INVALID` | blank / > 500 |
| 404 | review REMOVED or not visible to me |
| 409 `ALREADY_EXISTS` | I already have an unresolved report on this review |
Effects: `report` type REVIEW, OPEN, status log FILED, `REPORT_RECEIVED` to the reporter.

## Moderation — `POST /admin/reviews/{id}/keep` · `/remove`
```json
{ "reason": "The comment describes the handoff; no insult." }
```
→ 200 `{ "review": Review }` (with `visibility`).
| Action | Effect |
|---|---|
| keep | the review stays VISIBLE |
| remove | VISIBLE → REMOVED; it leaves the average and the organizations' lists |

Both, in one transaction:
- a `review_moderation_log` row;
- every unresolved REVIEW report of the review → RESOLVED, with the reason as `resolution_text` and a status-log row RESOLVED by the ADMIN;
- one AdminActionLog row, `REVIEW_KEPT` / `REVIEW_REMOVED`;
- `REVIEW_DECISION` to the reviewer and those reporters (params `review_id`, `decision` KEEP/REMOVE).

Errors: 400 `reason` (`REASON_REQUIRED` / `LENGTH_INVALID`); 403 for organizations; 404; 409 `NO_OPEN_REPORT` (no unresolved report on the review); 409 `INVALID_STATUS` + `current_status` `REMOVED`.
Restore is not built (brief C8, D-28).

## Report queue (read only here; 2.11 adds notes, investigate, resolve)
`GET /admin/reports?type=REVIEW&status=OPEN&page=1`
```json
{ "items": [ { "id": "…", "type": "REVIEW", "status": "OPEN", "problem_type": null, "description": "The comment insults our volunteers.",
               "reporter": { "id": "…", "name": "…", "org_type": "DONATOR" },
               "parties": [ { "id": "…", "name": "…", "org_type": "RECEIVER" }, { "id": "…", "name": "…", "org_type": "DONATOR" } ],
               "donation_id": null, "review_id": "…", "resolution_text": null, "resolved_at": null, "created_at": "…" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
- Newest first.
- `parties`: for a REVIEW report, the reviewer and the reviewee; for a DONATION report, the donor and the charity.
- `status` / `type` filters are optional; an unknown value → 400 `INVALID_FORMAT`.

`GET /admin/reports/{id}` → `{ "report": ProblemReport (+ "status_history"), "review": Review | null }`.
