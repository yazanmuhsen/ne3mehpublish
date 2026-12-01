# API contract — Module 2.16 USVR (Volunteer Opportunities and Applications)

**Sources:** DR §2.16 (FR-USVR-01…12, AC-USVR-01/02), D-04, D-18, NFR-PRIV-02, §2.8; openapi v1.1 (Volunteering); SD v1.2 §6, §8; brief [2.16-usvr.md](../plan/modules/2.16-usvr.md) (C1–C11).
Conventions as in [dcc.md](dcc.md). Times are HH:MM in Asia/Amman; *start* = date + start_time.

## GR-02 per endpoint
| Endpoint | Role / org type | Ownership | State |
|---|---|---|---|
| `POST /opportunities` | ORG Approved, RECEIVER | — | — |
| `GET /opportunities` (browse) | ORG Approved, VOLUNTEER_PROVIDER | — | OPEN, start in the future, charity Approved |
| `GET /opportunities/mine` | RECEIVER | own | — |
| `GET /opportunities/{id}` | RECEIVER, VOLUNTEER_PROVIDER, ADMIN | owner; providers while Open/Filled and not started, or when they applied; admin (else 404) | — |
| `PATCH /opportunities/{id}` | RECEIVER | owner | OPEN/FILLED and today < date (`INVALID_STATUS`) |
| `POST /opportunities/{id}/cancel` | RECEIVER | owner | OPEN/FILLED |
| `POST /opportunities/{id}/complete` | RECEIVER | owner | OPEN/FILLED and the end has passed |
| `GET /opportunities/{id}/applications` | RECEIVER, ADMIN | owner; admin | — |
| `POST /opportunities/{id}/applications` | VOLUNTEER_PROVIDER | visible | OPEN and not started |
| `GET /applications/mine` | VOLUNTEER_PROVIDER | own | — |
| `POST /applications/{id}/accept` · `/reject` | RECEIVER | owner of the opportunity | application PENDING, opportunity OPEN/FILLED, not started |
| `POST /applications/{id}/withdraw` | VOLUNTEER_PROVIDER | applicant | PENDING/ACCEPTED, not started |
| `GET /admin/opportunities` | ADMIN | — | — |

## Create — `POST /opportunities`
```json
{ "client_request_id": "…", "title": "Food parcel packing day", "activity_description": "Packing 300 parcels for families.",
  "responsibilities": "Sorting, packing, loading.", "volunteers_needed": 20, "address_text": "45 University St, Amman",
  "latitude": 31.9896, "longitude": 35.8723, "date": "2026-12-12", "start_time": "09:00", "end_time": "13:00",
  "required_skills": null, "minimum_age": 14 }
```
→ 201 `{ "opportunity": Opportunity }`; the same `client_request_id` again → 200. OPPORTUNITY_PUBLISHED goes to every Approved Volunteer Provider.

`Opportunity`:
```json
{ "id": "…", "charity": { "id": "…", "name": "جمعية الخير", "org_type": "RECEIVER", "kind": null, "description": null, "logo_url": null,
  "tags": [ … ], "rating": null }, "status": "OPEN", "version": 1, "accepted_participants": 0, "approx_distance_km": 3,
  "my_application_id": null, "cancel_reason": null, "created_at": "…", "title": "…", "activity_description": "…",
  "responsibilities": "…", "volunteers_needed": 20, "address_text": "…", "latitude": 31.9896, "longitude": 35.8723,
  "date": "2026-12-12", "start_time": "09:00", "end_time": "13:00", "required_skills": null, "minimum_age": 14 }
```
Errors:
- 400 with the field: `FIELD_REQUIRED`, `LENGTH_INVALID` (text lengths), `VALUE_OUT_OF_RANGE` (needed, age, coordinates, date before today, end not after start), `INVALID_FORMAT`;
- 403 for non-Receivers.

## Edit — `PATCH /opportunities/{id}`
Any create field (except `client_request_id`) plus `expected_version` → 200 `{ "opportunity": … }`.
- 409 `OPPORTUNITY_CHANGED` + `current_version` when the version is stale.
- 409 `INVALID_STATUS` when not Open/Filled, or the date has come.
- 400 `volunteers_needed` `VALUE_OUT_OF_RANGE` when below the accepted participants.
- The status is re-evaluated (FILLED ⇔ accepted ≥ needed). A date, time or location change sends OPPORTUNITY_CHANGED to providers with Pending or Accepted applications.

## Cancel — `POST /opportunities/{id}/cancel` `{ "reason": "Venue unavailable." }`
→ 200 with the opportunity CANCELLED. Pending and Accepted applications become CANCELLED, and OPPORTUNITY_CANCELLED goes to their providers. Errors: 400 `reason` `REASON_REQUIRED` / `LENGTH_INVALID`; 409 `INVALID_STATUS`.

## Complete — `POST /opportunities/{id}/complete`
```json
{ "attendance": [ { "application_id": "…", "attended_count": 11 }, { "application_id": "…", "attended_count": 8 } ] }
```
→ 200 with the opportunity COMPLETED.
- `attended_count` is stored on each accepted application.
- Pending applications become CLOSED.
- Errors:
  - 409 `INVALID_STATUS` before the end or when not Open/Filled;
  - 400 `attendance` `VALUE_OUT_OF_RANGE` (not exactly the accepted applications);
  - 400 `attendance[i].attended_count` `VALUE_OUT_OF_RANGE` (outside 0..participant_count).

## Apply — `POST /opportunities/{id}/applications`
```json
{ "client_request_id": "…", "participant_count": 12, "note": "Grade 11 students with two teachers.",
  "contact_name": "Rana Odeh", "contact_phone": "+962791112233", "declaration_accepted": true }
```
→ 201 `{ "application": Application }`; the same `client_request_id` again → 200. APPLICATION_RECEIVED goes to the charity.

`Application`:
```json
{ "id": "…", "opportunity_id": "…", "opportunity_title": "Food parcel packing day",
  "provider": { "id": "…", "name": "Amman Model School", "kind": "INSTITUTIONAL" }, "participant_count": 12, "note": "…",
  "status": "ACCEPTED", "decision_reason": null, "attended_count": null,
  "counterpart_contact": { "name": "هدى كمال", "phone": "+962781112233" }, "created_at": "…" }
```
`counterpart_contact` is set only when ACCEPTED:
- for the charity: the provider's application contact;
- for the provider: the charity's profile contact person and phone.

| Error | When |
|---|---|
| 400 `PARTICIPANTS_BELOW_MINIMUM` | independent account whose declared count is < 5, or participant_count < 5 (AC-USVR-01) |
| 400 `participant_count` `VALUE_OUT_OF_RANGE` | < 1, > volunteers_needed, or > the independent account's declared count |
| 400 `declaration_accepted` `FIELD_REQUIRED` | not true |
| 400 `contact_phone` `INVALID_FORMAT` · `contact_name` `LENGTH_INVALID` · `note` `LENGTH_INVALID` | |
| 404 | not visible |
| 409 `INVALID_STATUS` + `current_status` | Filled, Cancelled, Completed, or started |
| 409 `ALREADY_EXISTS` | this provider already applied (any status) |

## Decide — `POST /applications/{id}/accept` `{ "confirm_over_capacity": false }` · `/reject` `{ "reason": "…" }`
→ 200 `{ "application": … }`.
- **Accept:** 409 `CONFIRMATION_REQUIRED` when accepted + count > needed without confirming. The opportunity becomes FILLED when accepted ≥ needed. APPLICATION_ACCEPTED goes to the provider.
- **Reject:** optional reason ≤ 500 (`LENGTH_INVALID`). APPLICATION_REJECTED goes to the provider.
- 409 `INVALID_STATUS` when the application is not PENDING, the opportunity is not Open/Filled, or it has started.

## Withdraw — `POST /applications/{id}/withdraw`
→ 200, with the application WITHDRAWN.
- Withdrawing an accepted application below the needed count before the date returns the opportunity to OPEN (AC-USVR-02).
- APPLICATION_WITHDRAWN goes to the charity.
- 409 `INVALID_STATUS` when not Pending/Accepted or after the start.

## Lists (20 per page)
- `GET /opportunities?q=&from=&to=&max_distance_km=&page=`: soonest first.
- `GET /opportunities/mine?status=`.
- `GET /opportunities/{id}/applications`: oldest first.
- `GET /applications/mine?status=`.
- `GET /admin/opportunities?status=&charity_id=`: newest first.
