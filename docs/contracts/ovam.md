# API contract — Module 2.1 OVAM

**Sources:**
- Module file `Ne3meh_Module_2.1_OVAM.md` §3: endpoints 1–26, numbered as there.
- DR §2.1.
- openapi.yaml, where the module file is silent.

**Conventions (GR-04 and [foundation.md](foundation.md)):**
- Base `/api/v1`, JSON UTF-8, UUID ids, ISO-8601 UTC timestamps.
- Uploads are `multipart/form-data`, one file per request.
- Auth is `Authorization: Bearer <session.token>`; a session expires after 1800 s without use.
- Lists: `?page=` (from 1), fixed `page_size` 20, `{items, page, page_size, total}`.

**Error body:** `{"error": {"code", "message", "fields"?, "current_status"?, "locked_until"?}}`.

**Errors every authenticated endpoint can return** (GR-02 step 1, foundation): 401 `UNAUTHENTICATED`, 401 `SESSION_EXPIRED`, 403 `ACCOUNT_SUSPENDED`, 403 `ACCOUNT_DEACTIVATED` (session ended), 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`. These aren't repeated below.

## Enumerations
| Name | Values |
|---|---|
| `role` | `ORG`, `ADMIN` |
| `status` | `PENDING`, `APPROVED`, `REJECTED`, `SUSPENDED`, `DEACTIVATED` |
| `category` | `BUSINESS`, `CHARITY`, `SCHOOL`, `UNIVERSITY`, `INDEPENDENT_VOLUNTEER` |
| `org_type` | `DONATOR`, `RECEIVER`, `VOLUNTEER_PROVIDER` |
| `kind` | `INSTITUTIONAL`, `INDEPENDENT`, or null |
| `preferred_language` | `AR`, `EN` |
| Status-log `event` | `REGISTERED`, `APPROVED`, `REJECTED`, `RESUBMITTED`, `SUSPENDED`, `DEACTIVATED`, `REACTIVATED` |
| `actor_type` | `ADMIN`, `ORGANIZATION`, `SYSTEM` |
| Change-request `status` | `PENDING`, `APPROVED`, `REJECTED`, `CANCELLED` |

Category → type/kind (BR-OVAM-01):
- BUSINESS → DONATOR
- CHARITY → RECEIVER
- SCHOOL, UNIVERSITY → VOLUNTEER_PROVIDER / INSTITUTIONAL
- INDEPENDENT_VOLUNTEER → VOLUNTEER_PROVIDER / INDEPENDENT

## Field validation (BR-OVAM-04) → `fields[].code`
| Field | Rule | Codes |
|---|---|---|
| category | one of the five | `FIELD_REQUIRED`, `CATEGORY_INVALID` |
| name | 2–100 after trim | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| registration_number | 3–50, where required | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| address_text | 1–200 | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| latitude / longitude | both or neither; −90..90 / −180..180; required for BUSINESS and CHARITY | `LOCATION_REQUIRED`, `LOCATION_INVALID` |
| contact_person_name | 2–100 | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| email | valid format; lowercased | `FIELD_REQUIRED`, `EMAIL_INVALID` |
| phone | optional "+" then 8–15 digits; Eastern Arabic digits normalized first (BR-BIA-01) | `FIELD_REQUIRED`, `PHONE_INVALID` |
| password / new_password | ≥ 8, a letter and a digit | `FIELD_REQUIRED`, `PASSWORD_WEAK` |
| participant_count | INDEPENDENT_VOLUNTEER only, whole number ≥ 1 | `FIELD_REQUIRED`, `PARTICIPANTS_INVALID` |
| description | ≤ 500 | `LENGTH_INVALID` |
| document | where required; PDF/JPG/PNG ≤ 5 MB | `DOCUMENT_REQUIRED` (field) · 413 `FILE_TOO_LARGE` · 415 `FILE_TYPE_NOT_ALLOWED` |
| logo | JPG/PNG ≤ 5 MB | 413 `FILE_TOO_LARGE` · 415 `FILE_TYPE_NOT_ALLOWED` |
| reason | required where stated; not blank after trim; ≤ 500 | `REASON_REQUIRED`, `LENGTH_INVALID` |
| preferred_language | `AR` / `EN` | `FIELD_REQUIRED`, `INVALID_FORMAT` |

## Account object
Returned by endpoints 1, 2, 6, 7, 10 and 13–19. Null fields are returned as `null`.

```json
{ "id": "3f2b8c1e-0a44-4d7e-9b1a-5c6d7e8f9a01", "role": "ORG", "email": "sara@alamal.example",
  "category": "BUSINESS", "org_type": "DONATOR", "kind": null, "status": "APPROVED",
  "name": "Al-Amal Restaurant", "registration_number": "123456", "description": null,
  "address_text": "12 Rainbow St, Amman", "latitude": 31.9539, "longitude": 35.9106,
  "contact_person_name": "Sara Khaled", "phone": "+962791234567",
  "logo_url": "/api/v1/organizations/3f2b…/logo", "has_document": true, "participant_count": null,
  "preferred_language": "EN",
  "last_decision": null,
  "pending_change_request": { "id": "a71c…", "requested_name": "Al-Amal Foods",
                              "requested_registration_number": null, "created_at": "2026-11-07T10:00:00Z" },
  "created_at": "2026-11-06T08:00:00Z" }
```
- `last_decision` (`{event, reason, at}`) is filled only while the status is REJECTED.
- `pending_change_request` is filled only while one is PENDING.
- `logo_url` is null without a logo.
- Administrator accounts return the identity fields only (`id`, `role`, `email`, `status` = APPROVED, `name`, `preferred_language`); all org fields are null.

## Session object
`{"token": "…", "idle_timeout_seconds": 1800}`. The token is opaque, 256-bit, and stored as SHA-256 on the server.

---

## Public endpoints (no auth; rate-limited, SD ED-13: 10/min per IP and per email → 429 `RATE_LIMITED`)

### 1. `POST /auth/register` · multipart
FR-OVAM-01.1–01.5, PFR-OVAM-01.2/01.3, BR-OVAM-05.7

Request parts:

| Part | Notes |
|---|---|
| `category`, `name`, `address_text`, `contact_person_name`, `email`, `phone`, `password`, `preferred_language` | All required |
| `registration_number` | All except INDEPENDENT_VOLUNTEER |
| `latitude`, `longitude` | Required for BUSINESS and CHARITY, optional otherwise |
| `participant_count` | INDEPENDENT_VOLUNTEER only |
| `document` (file) | All except INDEPENDENT_VOLUNTEER |

`role`, `status`, `org_type` and `kind` are **ignored** if sent (AC-06). Parts that don't apply to the category (e.g. `participant_count` for BUSINESS) are ignored.

```
category=BUSINESS  name=Al-Amal Restaurant  registration_number=123456
address_text=12 Rainbow St, Amman  latitude=31.9539  longitude=35.9106
contact_person_name=Sara Khaled  email=Sara@AlAmal.example  phone=+962791234567
password=Secret123  preferred_language=EN  document=<licence.pdf>
```
**201**
```json
{ "account": { "id": "3f2b…", "status": "PENDING", "org_type": "DONATOR", "kind": null,
               "email": "sara@alamal.example", "…": "…" },
  "session": { "token": "…", "idle_timeout_seconds": 1800 } }
```
In one transaction: the account (PENDING), status log `REGISTERED` (actor ORGANIZATION = the new account), the stored document, and the session.

**Errors:**
- 400 `VALIDATION_ERROR` (field codes above)
- 409 `EMAIL_TAKEN` (any existing email, any case, any status, AC-01/42)
- 413 `FILE_TOO_LARGE`
- 415 `FILE_TYPE_NOT_ALLOWED`
- 429 `RATE_LIMITED`

### 2. `POST /auth/login`
FR-OVAM-04.1/04.2/04.6, BR-OVAM-05

`{"email": "sara@alamal.example", "password": "Secret123"}`

**200** `{"session": {…}, "account": {…Account…}}`. The account's `preferred_language` is applied by the app (FR-BIA-03).

Order (logic note 2):
1. Find the account by lowercase email.
2. If `locked_until` > now → 423.
3. Check the password. A failure → `failed_login_count + 1`; the 5th failure sets `locked_until = now + login_lockout_minutes`, resets the count, and → 423.
4. Status SUSPENDED/DEACTIVATED → 403.
5. Reset the count and the lock; create the session.

**Errors:**
- 400 `VALIDATION_ERROR`
- 401 `INVALID_CREDENTIALS` (unknown email and wrong password give the same answer)
- 423 `ACCOUNT_LOCKED`, e.g. `{"error": {"code": "ACCOUNT_LOCKED", "message": "Too many failed attempts.", "locked_until": "2026-11-06T16:15:00Z"}}`
- 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` (only after the correct password)
- 429 `RATE_LIMITED`

### 4. `POST /auth/password-reset/request`
FR-OVAM-04.3, BR-OVAM-05.5

`{"email": "sara@alamal.example"}`

**202** `{}`, always, registered or not.

If the email exists: earlier unused tokens are invalidated, a new token is stored as its hash and expires after `password_reset_validity_minutes` (60), and `send_account_email(PASSWORD_RESET)` gets the link `ne3meh://reset?token=<token>`.

**Errors:** 400 `VALIDATION_ERROR` (`EMAIL_INVALID`) only for a malformed address · 429 `RATE_LIMITED`.

### 5. `POST /auth/password-reset/confirm`
FR-OVAM-04.3

`{"token": "9d1f…", "new_password": "NewSecret456"}`

**204.** Sets the password, marks the token used, and clears `failed_login_count` and `locked_until`. Other sessions stay open (A-OVAM-17). Works for any status.

**Errors:**
- 400 `INVALID_OR_EXPIRED_TOKEN` (used, expired, replaced or unknown)
- 400 `VALIDATION_ERROR` (`PASSWORD_WEAK`, `FIELD_REQUIRED`)

---

## Own-account endpoints

| # | Method · path | Role | Status gate | Other checks |
|---|---|---|---|---|
| 3 | `POST /auth/logout` | ORG, ADMIN | any reaching auth | — |
| 6 | `GET /me` | ORG, ADMIN | PENDING / REJECTED / APPROVED | — |
| — | `PUT /me/language` | ORG, ADMIN (C2) | PENDING / REJECTED / APPROVED | — |
| 7 | `PATCH /me` | ORG | APPROVED or REJECTED (PENDING → 403 `NOT_EDITABLE_IN_STATUS`) | field table |
| 8 | `PUT /me/logo` | ORG | APPROVED or REJECTED (PENDING → 403 `NOT_EDITABLE_IN_STATUS`) | — |
| 9 | `PUT /me/document` | ORG | REJECTED only (APPROVED/PENDING → 403 `NOT_EDITABLE_IN_STATUS`) | — |
| 10 | `POST /me/resubmit` | ORG | REJECTED (else 409 `INVALID_STATUS`) | completeness for the category |
| 20 | `POST /me/change-requests` | ORG | APPROVED (else 403 `ACCOUNT_NOT_APPROVED`) | category not INDEPENDENT (403 `FORBIDDEN`) |
| 21 | `DELETE /me/change-requests/current` | ORG | APPROVED (else 403 `ACCOUNT_NOT_APPROVED`) | a pending request exists (404) |

An ADMIN calling 7–10, 20 or 21 → 403 `FORBIDDEN`.

### 3. `POST /auth/logout`
No body. **204.** Ends this session only.

### 6. `GET /me`
**200** `{"account": {…Account…}}`.

### `PUT /me/language`
FR-BIA-03

`{"preferred_language": "AR"}` → **204.** A no-op changes nothing.

**Errors:** 400 `VALIDATION_ERROR`.

### 7. `PATCH /me`
FR-OVAM-05.1/05.2

Partial JSON update. `null` clears an optional field (description, latitude + longitude together for categories where the pin is optional).

`{"description": "Family restaurant since 1998", "phone": "+962791112233", "address_text": "14 Rainbow St, Amman"}`

| Field | APPROVED | REJECTED |
|---|---|---|
| description, address_text, latitude, longitude, phone, contact_person_name | ✓ | ✓ |
| participant_count | INDEPENDENT only | INDEPENDENT only |
| name | INDEPENDENT only (others → `USE_CHANGE_REQUEST`) | ✓ |
| registration_number | `USE_CHANGE_REQUEST` (INDEPENDENT → `FIELD_NOT_EDITABLE`) | ✓ (where the category has one) |
| category | `FIELD_NOT_EDITABLE` | ✓ (type and kind re-derived; fields the new category doesn't use are cleared) |
| email, role, status, org_type, kind, any unknown field | `FIELD_NOT_EDITABLE` | `FIELD_NOT_EDITABLE` |

**200** `{"account": {…}}`.

**Errors:**
- 400 `VALIDATION_ERROR`
- 400 `FIELD_NOT_EDITABLE` (+ `fields` naming the field)
- 400 `USE_CHANGE_REQUEST` (+ `fields`)
- 403 `NOT_EDITABLE_IN_STATUS`

### 8. `PUT /me/logo`
Multipart, part `file` (JPG/PNG ≤ 5 MB).

**200** `{"logo_url": "/api/v1/organizations/3f2b…/logo"}`. The old file is kept but no longer referenced (C1).

**Errors:** 400 `VALIDATION_ERROR` (`FIELD_REQUIRED` on `file`) · 413 · 415 · 403 `NOT_EDITABLE_IN_STATUS`.

### 9. `PUT /me/document`
Multipart, part `file` (PDF/JPG/PNG ≤ 5 MB).

**200** `{"has_document": true}`.

**Errors:** 400 `VALIDATION_ERROR` · 413 · 415 · 403 `NOT_EDITABLE_IN_STATUS` (AC-40).

### 10. `POST /me/resubmit`
No body. **200** `{"account": {…"status": "PENDING"…}}`. Writes status log `RESUBMITTED` (actor ORGANIZATION).

**Errors:**
- 400 `VALIDATION_ERROR`: whatever the current category requires and is missing, e.g. `registration_number`/`FIELD_REQUIRED`, `document`/`DOCUMENT_REQUIRED`, `latitude`/`LOCATION_REQUIRED`, `participant_count`/`FIELD_REQUIRED`
- 409 `INVALID_STATUS` + `current_status`

### 20. `POST /me/change-requests`
FR-OVAM-05.2, BR-OVAM-12. Multipart:

`requested_name=Al-Amal Foods · requested_registration_number=654321 · document=<new-licence.pdf>`

Both requested values are optional, but at least one must differ from the current value (trimmed). A document is required when `requested_registration_number` is sent; it's optional for a name-only request.

**201**
```json
{ "change_request": { "id": "a71c…", "status": "PENDING", "account_id": "3f2b…",
                      "requested_name": "Al-Amal Foods", "requested_registration_number": "654321",
                      "document_available": true, "created_at": "2026-11-07T10:00:00Z" } }
```
**Errors:**
- 400 `VALIDATION_ERROR` (`CHANGE_NOTHING_CHANGED` on `requested_name`, `DOCUMENT_REQUIRED` on `document`, `LENGTH_INVALID`)
- 409 `CHANGE_REQUEST_PENDING`
- 403 `FORBIDDEN` (INDEPENDENT_VOLUNTEER)
- 413 · 415

### 21. `DELETE /me/change-requests/current`
**204.** Sets the request CANCELLED, decided_by ORGANIZATION.

**Errors:** 404 `NOT_FOUND` (none pending) · 409 `INVALID_STATUS` + `current_status` (an administrator decided first, AC-36).

---

## Public profile (role ORG; status gate APPROVED; target must be an APPROVED ORG, else 404)

### 11. `GET /organizations/{id}`
FR-OVAM-05.3, BR-OVAM-06

**200**
```json
{ "organization": { "id": "…", "name": "Al-Amal Restaurant", "org_type": "DONATOR", "kind": null,
                    "description": "Family restaurant since 1998", "logo_url": "/api/v1/organizations/…/logo",
                    "tags": [], "rating": null } }
```
`rating: null` means "No ratings yet"; otherwise it is `{"average": 4.5, "count": 12}` (2.13). `tags` come from 2.15. It never contains contact data, the address, the pin, the registration number or the participant count.

**Errors:** 404 `NOT_FOUND` (unknown id, an administrator, or not APPROVED; AC-23, AC-39) · 403 `ACCOUNT_NOT_APPROVED` (the caller isn't approved).

### `GET /organizations/{id}/logo`
**200** file stream (`image/jpeg` / `image/png`). The caller may be the owner (any status reaching auth), any APPROVED account viewing an APPROVED organization, or an admin.

**Errors:** 404 `NOT_FOUND`.

---

## Administrator endpoints
Role ADMIN (else 403 `FORBIDDEN`). The target must be an ORG account, else 404 `NOT_FOUND` (AC-39). Every write also writes one `admin_action_log` row in the same transaction (GR-10).

### 12. `GET /admin/accounts?status=PENDING&page=1`
FR-OVAM-02.5

`status` is optional (any status value; omitted = all). PENDING sorts oldest first; the others newest first. Administrators are never listed.

**200**
```json
{ "items": [ { "id": "3f2b…", "name": "Al-Amal Restaurant", "category": "BUSINESS", "org_type": "DONATOR",
               "status": "PENDING", "submitted_at": "2026-11-06T08:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1 }
```
`submitted_at` is the time of the latest REGISTERED or RESUBMITTED event.

**Errors:** 400 `VALIDATION_ERROR` (bad `status` or `page`).

### 13. `GET /admin/accounts/{id}`
FR-OVAM-02.1

**200**
```json
{ "account": { …Account… },
  "status_history": [ { "event": "SUSPENDED", "from_status": "APPROVED", "to_status": "SUSPENDED",
                        "actor_type": "ADMIN", "actor_name": "Admin Lina", "reason": "Complaint #14",
                        "at": "2026-11-09T12:00:00Z" },
                      { "event": "REGISTERED", "from_status": null, "to_status": "PENDING",
                        "actor_type": "ORGANIZATION", "actor_name": "Al-Amal Restaurant", "reason": null,
                        "at": "2026-11-06T08:00:00Z" } ],
  "document_available": true }
```
The history is newest first. `actor_name` is the admin's display name, the organization's name, or `"System"`.

### 14. `GET /admin/accounts/{id}/document`
**200** file stream with its content type · 404 (no document).

### 15–19. Status actions → **200** `{"account": {…}}`
| # | Path | Body | Allowed from → to | After commit |
|---|---|---|---|---|
| 15 | `POST /admin/accounts/{id}/approve` | none | PENDING → APPROVED | ACCOUNT_APPROVED: email + in-app + push |
| 16 | `POST /admin/accounts/{id}/reject` | `{"reason": "Licence unreadable"}` (required) | PENDING → REJECTED | ACCOUNT_REJECTED: email + in-app + push |
| 17 | `POST /admin/accounts/{id}/suspend` | `{"reason": "Complaint #14"}` (required) | APPROVED → SUSPENDED | ACCOUNT_SUSPENDED: email; COUNTERPARTY_UNAVAILABLE to P1's recipients |
| 18 | `POST /admin/accounts/{id}/deactivate` | `{"reason": "Closed permanently"}` (required) | APPROVED / SUSPENDED → DEACTIVATED | ACCOUNT_DEACTIVATED: email; COUNTERPARTY_UNAVAILABLE |
| 19 | `POST /admin/accounts/{id}/reactivate` | `{"reason": "Issue resolved"}` (optional) or `{}` | SUSPENDED → APPROVED | ACCOUNT_REACTIVATED: email + in-app + push; TR8 (P8 matching) |

**17 and 18 run in one transaction:**
1. the conditional status update
2. the status log and the admin action
3. the PENDING change request → CANCELLED (decided_by SYSTEM)
4. P1 `cancel_pending_proposals`
5. the account's open sessions ended

Any failure rolls everything back (AC-37).

**Errors:**
- 400 `VALIDATION_ERROR` (`REASON_REQUIRED`, `LENGTH_INVALID` on `reason`)
- 409 `INVALID_STATUS`, e.g. `{"error": {"code": "INVALID_STATUS", "message": "…", "current_status": "APPROVED"}}`

### 22. `GET /admin/change-requests?status=PENDING&page=1`
FR-OVAM-05.4

`status` is optional; PENDING sorts oldest first, others newest first.

**200**
```json
{ "items": [ { "id": "a71c…", "account_id": "3f2b…", "account_name": "Al-Amal Restaurant",
               "status": "PENDING", "created_at": "2026-11-07T10:00:00Z" } ],
  "page": 1, "page_size": 20, "total": 1 }
```

### 23. `GET /admin/change-requests/{id}`
**200**
```json
{ "change_request": { "id": "a71c…", "status": "PENDING", "account_id": "3f2b…", "account_name": "Al-Amal Restaurant",
    "current_name": "Al-Amal Restaurant", "requested_name": "Al-Amal Foods",
    "current_registration_number": "123456", "requested_registration_number": "654321",
    "document_available": true, "created_at": "2026-11-07T10:00:00Z",
    "decided_at": null, "decided_by_type": null, "reason": null } }
```
· 404.

### 24. `GET /admin/change-requests/{id}/document`
**200** file stream · 404.

### 25. `POST /admin/change-requests/{id}/approve`
No body. **200** `{"change_request": {…"status": "APPROVED"…}}`.

In one transaction (account row locked first):
- the request → APPROVED (decided_by ADMIN)
- the account's name and/or registration number replaced; the document reference replaced if the request has one
- the admin action written

After commit: CHANGE_REQUEST_APPROVED (in-app + push).

**Errors:** 409 `INVALID_STATUS` + `current_status` (cancelled or already decided).

### 26. `POST /admin/change-requests/{id}/reject`
`{"reason": "Number does not match document"}` → **200**. The request → REJECTED with the reason; the account is unchanged. After commit: CHANGE_REQUEST_REJECTED (in-app + push).

**Errors:** 400 `VALIDATION_ERROR` (`REASON_REQUIRED`, `LENGTH_INVALID`) · 409 `INVALID_STATUS`.

---

## Codes this module adds
These are registered with `register_error_codes` at import.

| Code | HTTP |
|---|---|
| `EMAIL_TAKEN` | 409 |
| `ACCOUNT_LOCKED` | 423 |
| `INVALID_OR_EXPIRED_TOKEN` | 400 |
| `FIELD_NOT_EDITABLE` | 400 |
| `USE_CHANGE_REQUEST` | 400 |
| `NOT_EDITABLE_IN_STATUS` | 403 |
| `CHANGE_REQUEST_PENDING` | 409 |
| `RATE_LIMITED` | 429 |

Field codes added: `EMAIL_INVALID`, `PHONE_INVALID`, `PASSWORD_WEAK`, `LOCATION_REQUIRED`, `LOCATION_INVALID`, `PARTICIPANTS_INVALID`, `DOCUMENT_REQUIRED`, `CATEGORY_INVALID`, `REASON_REQUIRED`, `CHANGE_NOTHING_CHANGED`.
