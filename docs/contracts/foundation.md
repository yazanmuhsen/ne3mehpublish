# API contract — Foundation (module 0)

Base path `/api/v1` · JSON UTF-8 · UUID ids · ISO-8601 UTC timestamps (GR-04).
Auth: `Authorization: Bearer <token>` (opaque, stored as SHA-256 on the server; NFR-SEC-07).

## Error body (every endpoint)

```json
{"error": {"code": "INVALID_STATUS", "message": "…", "fields": [{"field": "name", "code": "TOO_LONG"}], "current_status": "EXPIRED"}}
```

`fields`, `current_status`, `current_version`, `locked_until` and `cancel_reason` appear only when relevant. The app shows its own Arabic or English text for each `code`, never `message`.

| HTTP | Codes used by the foundation |
|---|---|
| 400 | `VALIDATION_ERROR` (+ `fields`) |
| 401 | `UNAUTHENTICATED`, `SESSION_EXPIRED`, `INVALID_CREDENTIALS` |
| 403 | `FORBIDDEN`, `ACCOUNT_NOT_APPROVED`, `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED` |
| 404 | `NOT_FOUND` (also unknown routes and methods) |
| 409 | `INVALID_STATUS` (+ `current_status`), `<ENTITY>_CHANGED` (+ `current_version`) |
| 413 / 415 | `FILE_TOO_LARGE` / `FILE_TYPE_NOT_ALLOWED` |
| 500 / 503 | `SERVER_ERROR` / `SERVICE_UNAVAILABLE` (nothing was changed) |

Generic `fields[].code` values (Q-04):
- `FIELD_REQUIRED`: missing
- `LENGTH_INVALID`: too short or too long
- `VALUE_OUT_OF_RANGE`: a number outside its range
- `INVALID_FORMAT`: wrong type or format

Modules add their own business field codes, e.g. `START_IN_PAST`. Field paths follow openapi.yaml: `collection_windows[1].end_time`.

JSON request bodies are limited to 64 KB (SD §13.4). A larger body gets 400 `VALIDATION_ERROR` with no `fields` (Q-10). Multipart uploads are exempt; their files are limited to 5 MB (GR-12).

## GR-02 check order (every endpoint)

1. authenticate → 401 `UNAUTHENTICATED` / `SESSION_EXPIRED`; 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` (the session is ended)
2. role → 403 `FORBIDDEN`
3. status gate (GR-01) → 403 `ACCOUNT_NOT_APPROVED`
4. organization type → 403 `FORBIDDEN`
5. ownership or involvement → 404 `NOT_FOUND`
6. target state → 409 `INVALID_STATUS` + `current_status`

Steps 1–4 are declared per endpoint with `access(...)`; steps 5–6 run in the handler (`load_owned`, `require_state`).

---

### GET /health
Public. `200 {"status":"ok","database":"ok"}` · `503 SERVICE_UNAVAILABLE` when the database is unreachable.

### POST /auth/login
Public.

Request: `{"email": "Donator@ne3meh.test ", "password": "…"}`. The email is trimmed and matched case-insensitively.

`200`:
```json
{"token": "N1o…43 chars", "account": {"id": "uuid", "email": "donator@ne3meh.test", "role": "ORG", "status": "APPROVED",
 "category": "BUSINESS", "org_type": "DONATOR", "kind": null, "name": "مطعم الياسمين", "language": "ar"}}
```

Errors:
- 401 `INVALID_CREDENTIALS`: unknown email and wrong password give the same answer.
- 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`: checked only after a correct password.
- 400 `VALIDATION_ERROR`

Pending and Rejected accounts log in (status screen). Lockout and the rate limit come with 2.1.

### POST /auth/logout
Any authenticated account, any status that reaches step 1. Ends this session only.

`204`. Errors: 401.

### GET /me
Any authenticated account, Pending and Rejected included (the status gate is skipped).

`200`: the same `account` object as login. The app routes from `role`, `status` and `org_type`.

### PUT /me/language
Any authenticated account (status gate skipped). Request `{"language": "ar" | "en"}`.

`200`: the account. Errors: 400 `VALIDATION_ERROR` (`language`), 401, 403.

A no-op changes nothing. The saved language is applied at the next login (FR-BIA-03).

Pagination (GR-13): no lists yet. Lists return `{items, page, page_size: 20, total}`, newest first.
