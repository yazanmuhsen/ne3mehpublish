# Open questions

One short question per row, with the requirement IDs it concerns. Answered questions stay here with their answer.

SD = `docs/specs/Ne3meh_System_Design.docx` v1.2 (2026-11-15). FRS = `docs/specs/Ne3meh_FRS_detailed.docx`.

| # | Module | Requirement IDs | Question | Asked | Answer | Answered |
|---|--------|-----------------|----------|-------|--------|----------|
| Q-01 | 0 | CLAUDE.md §2 | Which Developer Requirements file is current, and where are the other source files? | 2026-11-21 | The `.md` is current: the `.docx` in Downloads is the same v2.0 (2026-11-09). The user supplied DR `.md`, SD v1.2 and FRS; all three were copied to `docs/specs/`. The Module 2.1–2.5 files and the Decisions & Standards file are not supplied. SD's companions (`schema.sql`, `openapi.yaml`, diagrams zip) are not supplied either. | 2026-11-21 |
| Q-02 | 0 | GR-02, NFR-SEC-04, FR-OVAM-04 | What code for a missing/invalid token and for idle expiry? | 2026-11-21 | SD §10.2/§10.3: 401 `UNAUTHENTICATED` (no or unknown session); 401 `SESSION_EXPIRED` (idle > 30 min). | 2026-11-21 |
| Q-03 | 0 | GR-01, FR-OVAM-04/06 | What code refuses a Deactivated account? | 2026-11-21 | SD §10.2: 403 `ACCOUNT_DEACTIVATED` (Suspended → 403 `ACCOUNT_SUSPENDED`); the session is ended. | 2026-11-21 |
| Q-04 | 0 | GR-04 | What top-level code for validation failures, which per-field codes, and what code for server errors? | 2026-11-21 | SD §10.3: 400 `VALIDATION_ERROR`, 500 `SERVER_ERROR`, 503 `SERVICE_UNAVAILABLE`.

Field codes (`docs/specs/openapi.yaml`, FieldError; it gives examples, not a closed list):
- `FIELD_REQUIRED`: a missing field (openapi)
- `LENGTH_INVALID`: too short or too long (openapi)
- `VALUE_OUT_OF_RANGE`: a number outside its range (DR PFR-AIDM-04)
- `INVALID_FORMAT`: wrong type or format. No spec names one, so this is a **team decision** (the user asked me to resolve it).

Field paths follow openapi, e.g. `collection_windows[1].end_time`. | 2026-11-21 |
| Q-05 | 0 | GR-02 role step | What code when the role check fails? | 2026-11-21 | SD §10.2: 403 `FORBIDDEN` (`/admin/**` needs ADMIN, organization endpoints ORG). | 2026-11-21 |
| Q-06 | 0 | GR-12, NFR-SEC-06 | What codes for upload failures? | 2026-11-21 | SD §10.3/§13.4: 413 `FILE_TOO_LARGE`, 415 `FILE_TYPE_NOT_ALLOWED`; a storage failure → 500 `SERVER_ERROR` with nothing changed. | 2026-11-21 |
| Q-07 | 0 | FR-BIA-03 | At login, device language or account language? | 2026-11-21 | FRS FR-BIA-03.2: "save the language preference to the user account and apply it at the next login" → the **account's** saved language is applied at login. The device choice applies before login; once logged in, a change is saved to the account (`PUT /me/language`, SD §9.1). | 2026-11-21 |
| Q-08 | 0 | CLAUDE.md §2 | CLAUDE.md doesn't list SD or FRS as sources. Q-02..Q-07 above were answered from them because DR is silent there. Should CLAUDE.md §2 add SD (after the module files) and FRS (intent only, as SD §1.4 ranks it)? | 2026-11-21 | Yes (user approved). CLAUDE.md §2 updated. | 2026-11-21 |
| Q-09 | 0 | Part I §6 vs SD ED-10 / C-15 | SD stores settings as two typed single-row tables (`platform_settings`, `matching_settings`, each with a log) and moves "kg per meal" to a versioned impact factor (C-15, an engineering choice). DR §6 lists kg per meal as a setting. Plan: follow SD's two tables, and seed kg per meal in `platform_settings` as DR §6 says (DR wins); 2.10 decides on the factor. OK? | 2026-11-21 | Yes (user approved): two typed tables; kg per meal seeded in `platform_settings`; 2.10 revisits C-15. | 2026-11-21 |
| Q-10 | 0 | SD §13.4, GR-04 | SD limits JSON request bodies to 64 KB but names no error code for a larger body. Which code (and HTTP status) should it return? The limit isn't built until this is answered. | 2026-11-21 | 400 `VALIDATION_ERROR` with no `fields` (user decision). Built in `backend/app/core/body_limit.py`; multipart uploads are exempt (GR-12's 5 MB applies to them). | 2026-11-21 |
