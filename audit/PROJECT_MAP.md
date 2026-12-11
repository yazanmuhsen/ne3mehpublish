# Project map

Written in Phase 1 of the audit (2026-12-11). Branch `audit/full-review`, started from `main` at `2bdf724`.

## What Ne3meh is

A bilingual (Arabic/English) mobile app. Approved businesses ("Donators") give surplus food and goods to approved
charities ("Receivers"). Charities also post volunteer opportunities that schools, universities and independent groups
("Volunteer Providers") apply to. Administrators approve accounts and handle problems.

## Stack

| Part | Technology | Where |
|---|---|---|
| App | Flutter (Dart), `http`, `shared_preferences`, `flutter_map`, `file_picker`, `google_fonts` | `mobile/` |
| API | Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2, Alembic | `backend/app/` |
| Database | PostgreSQL 16 | `docker-compose.yml` (service `db`) |
| Background work | job and outbox rows in the database + one worker process (APScheduler) | `backend/app/worker.py`, `backend/app/core/jobs/` |
| AI | called only by the backend: `stub`, `demo` (scripted) or `anthropic` | `backend/app/core/ai/` |
| Push / email | Firebase Cloud Messaging / SMTP, both with a `LOG` stand-in | `backend/app/modules/na/` |
| CI | GitHub Actions: backend tests + migration on an empty database, app analyze + tests, Android build | `.github/workflows/ci.yml` |

The app talks only to the API. Only the API talks to the database and to the AI.

## Folders

| Path | What it is | In audit scope? |
|---|---|---|
| `backend/` | API, worker, migrations (18), tests (620 at the start of the audit) | yes |
| `mobile/` | the team's app. One code base, two builds: demo (default, sample data) and live (`--dart-define=LIVE=true`) | yes (the live build) |
| `mobile_legacy/` | the first app, kept only for its tests of the API layer | tests are run, code not audited |
| `docs/specs/` | requirements (authority: `Ne3meh_Developer_Requirements.md`), System Design, OpenAPI, FRS | read |
| `docs/contracts/`, `docs/plan/` | API contract per module, module briefs, questions, traceability | read |
| `site/`, branch `gh-pages`, `scripts/build_site.sh` | **the demo**: the published demo pages | **no: not touched** (see QUESTIONS.md Q-A1) |

## User roles and what gates them

| Role | Category | Can |
|---|---|---|
| Organization, type Donator | Business | create offers, answer matches, coordinate and hand over donations |
| Organization, type Receiver | Charity | create requests and volunteer opportunities, answer matches, confirm receipt, review donors |
| Organization, type Volunteer Provider | School, University, Independent | apply to volunteer opportunities |
| Administrator | (created outside the app with `python -m app.admin`) | approve/reject/suspend accounts, reports, settings, tags, placements, monitoring |

Account status: Pending → Approved / Rejected; Approved ↔ Suspended; Approved/Suspended → Deactivated (permanent).
Only Approved accounts use features. Every endpoint checks, in this order (GR-02, `backend/app/core/permissions.py`):
logged in → role → account status → organization type → ownership (answers 404, never 403) → state of the record.

## API endpoints (137)

Base path `/api/v1`. Generated from the running application.

| Area | Method | Path (under /api/v1) | What it does |
|---|---|---|---|
| AI extraction (2.3) | GET | `/ai-extractions` | Attention |
| AI extraction (2.3) | POST | `/ai-extractions` | Submit |
| AI extraction (2.3) | DELETE | `/ai-extractions/{extraction_id}` | Discard |
| AI extraction (2.3) | GET | `/ai-extractions/{extraction_id}` | Extraction |
| AI extraction (2.3) | POST | `/ai-extractions/{extraction_id}/retry` | Retry |
| AI extraction (2.3) | GET | `/drafts` | Drafts |
| AI extraction (2.3) | DELETE | `/drafts/{draft_id}` | Delete Draft |
| AI extraction (2.3) | GET | `/drafts/{draft_id}` | Draft |
| AI extraction (2.3) | PATCH | `/drafts/{draft_id}` | Save Draft |
| AI extraction (2.3) | POST | `/drafts/{draft_id}/confirm` | Confirm Draft |
| accounts (2.1) | GET | `/admin/accounts` | Admin Accounts |
| accounts (2.1) | GET | `/admin/accounts/{account_id}` | Admin Account |
| accounts (2.1) | POST | `/admin/accounts/{account_id}/approve` | Admin Approve |
| accounts (2.1) | POST | `/admin/accounts/{account_id}/deactivate` | Admin Deactivate |
| accounts (2.1) | GET | `/admin/accounts/{account_id}/document` | Admin Account Document |
| accounts (2.1) | POST | `/admin/accounts/{account_id}/reactivate` | Admin Reactivate |
| accounts (2.1) | POST | `/admin/accounts/{account_id}/reject` | Admin Reject |
| accounts (2.1) | POST | `/admin/accounts/{account_id}/suspend` | Admin Suspend |
| accounts (2.1) | GET | `/admin/change-requests` | Admin Change Requests |
| accounts (2.1) | GET | `/admin/change-requests/{cr_id}` | Admin Change Request |
| accounts (2.1) | POST | `/admin/change-requests/{cr_id}/approve` | Admin Approve Change Request |
| accounts (2.1) | GET | `/admin/change-requests/{cr_id}/document` | Admin Change Request Document |
| accounts (2.1) | POST | `/admin/change-requests/{cr_id}/reject` | Admin Reject Change Request |
| accounts (2.1) | POST | `/auth/login` | Login |
| accounts (2.1) | POST | `/auth/logout` | Logout |
| accounts (2.1) | POST | `/auth/password-reset/confirm` | Password Reset Confirm |
| accounts (2.1) | POST | `/auth/password-reset/request` | Password Reset Request |
| accounts (2.1) | POST | `/auth/register` | Register |
| accounts (2.1) | GET | `/me` | Me |
| accounts (2.1) | PATCH | `/me` | Update Profile |
| accounts (2.1) | POST | `/me/change-requests` | Submit Change Request |
| accounts (2.1) | DELETE | `/me/change-requests/current` | Cancel Change Request |
| accounts (2.1) | PUT | `/me/document` | Replace Document |
| accounts (2.1) | PUT | `/me/language` | Set Language |
| accounts (2.1) | PUT | `/me/logo` | Replace Logo |
| accounts (2.1) | POST | `/me/resubmit` | Resubmit |
| accounts (2.1) | GET | `/organizations/{account_id}` | Organization |
| accounts (2.1) | GET | `/organizations/{account_id}/logo` | Organization Logo |
| administration (2.11) | GET | `/admin/action-log` | Action Log |
| administration (2.11) | GET | `/admin/dashboard` | Dashboard |
| administration (2.11) | GET | `/admin/monitoring` | Monitoring |
| administration (2.11) | GET | `/admin/reports` | List Reports |
| administration (2.11) | GET | `/admin/reports/{report_id}` | Get Report |
| administration (2.11) | POST | `/admin/reports/{report_id}/investigate` | Investigate |
| administration (2.11) | POST | `/admin/reports/{report_id}/notes` | Add Note |
| administration (2.11) | POST | `/admin/reports/{report_id}/resolve` | Resolve |
| administration (2.11) | GET | `/admin/settings` | Get Settings |
| administration (2.11) | PUT | `/admin/settings` | Put Settings |
| administration (2.11) | GET | `/admin/settings/history` | Settings History |
| donations (2.6) | GET | `/donations` | Donations |
| donations (2.6) | GET | `/donations/{match_id}` | Donation |
| donations (2.6) | POST | `/donations/{match_id}/arrangement/accept` | Accept |
| donations (2.6) | POST | `/donations/{match_id}/arrangement/proposals` | Propose |
| donations (2.6) | POST | `/donations/{match_id}/arrangement/reject` | Reject |
| donations (2.6) | PUT | `/donations/{match_id}/handoff-contact` | Handoff Contact |
| donations (2.6) | GET | `/donations/{match_id}/messages` | Messages |
| donations (2.6) | POST | `/donations/{match_id}/messages` | Post Message |
| donations (2.6) | POST | `/donations/{match_id}/reports` | Report |
| handoff (2.7) | POST | `/admin/donations/{match_id}/cancel` | Cancel |
| handoff (2.7) | POST | `/admin/donations/{match_id}/complete` | Complete |
| handoff (2.7) | POST | `/admin/donations/{match_id}/extend` | Extend |
| handoff (2.7) | POST | `/admin/donations/{match_id}/under-review` | Under Review |
| handoff (2.7) | POST | `/donations/{match_id}/confirmations` | Confirm |
| health | GET | `/health` | Health |
| impact (2.10) | GET | `/admin/impact-factors` | List Factors |
| impact (2.10) | POST | `/admin/impact-factors` | Add Factor |
| impact (2.10) | GET | `/admin/impact/overview` | Overview |
| impact (2.10) | GET | `/impact-reports` | List Reports |
| impact (2.10) | POST | `/impact-reports` | Create Report |
| impact (2.10) | GET | `/impact-reports/{report_id}` | Get Report |
| impact (2.10) | GET | `/impact-reports/{report_id}/file` | Report File |
| impact (2.10) | GET | `/impact/me` | My Impact |
| matching (2.5) | GET | `/admin/matches` | Admin Matches |
| matching (2.5) | GET | `/admin/matches/{match_id}` | Admin Match |
| matching (2.5) | GET | `/admin/matching-settings` | Get Settings |
| matching (2.5) | PUT | `/admin/matching-settings` | Put Settings |
| matching (2.5) | GET | `/admin/matching-settings/history` | Settings History |
| matching (2.5) | GET | `/browse/offers` | Browse |
| matching (2.5) | GET | `/browse/offers/{offer_id}` | Browse Offer |
| matching (2.5) | GET | `/matches/inbox` | Inbox |
| matching (2.5) | GET | `/matches/{match_id}` | Match Detail |
| matching (2.5) | POST | `/matches/{match_id}/accept` | Accept |
| matching (2.5) | POST | `/matches/{match_id}/reject` | Reject |
| matching (2.5) | GET | `/offers/{offer_id}/matches` | Offer Matches |
| matching (2.5) | GET | `/requests/{request_id}/matches` | Request Matches |
| notifications (2.8) | POST | `/me/device-tokens` | Register Device Token |
| notifications (2.8) | GET | `/notifications` | List Notifications |
| notifications (2.8) | POST | `/notifications/read-all` | Mark All Read |
| notifications (2.8) | POST | `/notifications/{notification_id}/read` | Mark Read |
| offers (2.2) | POST | `/offers` | Create Offer |
| offers (2.2) | GET | `/offers/mine` | My Offers |
| offers (2.2) | GET | `/offers/{offer_id}` | Offer Detail |
| offers (2.2) | PATCH | `/offers/{offer_id}` | Edit Offer |
| offers (2.2) | POST | `/offers/{offer_id}/cancel` | Cancel Offer |
| offers (2.2) | GET | `/offers/{offer_id}/history` | Offer History |
| offers (2.2) | POST | `/offers/{offer_id}/photos` | Add Offer Photo |
| offers (2.2) | DELETE | `/offers/{offer_id}/photos/{photo_id}` | Remove Offer Photo |
| offers (2.2) | GET | `/offers/{offer_id}/photos/{photo_id}/file` | Offer Photo File |
| recognition (2.14) | GET | `/admin/placements` | List Placements |
| recognition (2.14) | POST | `/admin/placements` | Create |
| recognition (2.14) | GET | `/admin/placements/suggestions` | Suggestions |
| recognition (2.14) | DELETE | `/admin/placements/{placement_id}` | Remove |
| recognition (2.14) | PATCH | `/admin/placements/{placement_id}` | Update |
| recognition (2.14) | GET | `/placements/active` | Active |
| recognition (2.14) | GET | `/recognition/top-contributors` | Top Contributors |
| requests (2.4) | POST | `/requests` | Create Request |
| requests (2.4) | GET | `/requests/mine` | My Requests |
| requests (2.4) | GET | `/requests/{request_id}` | Request Detail |
| requests (2.4) | PATCH | `/requests/{request_id}` | Edit Request |
| requests (2.4) | POST | `/requests/{request_id}/close` | Close Request |
| requests (2.4) | GET | `/requests/{request_id}/history` | Request History |
| reviews (2.13) | POST | `/admin/reviews/{review_id}/keep` | Keep |
| reviews (2.13) | POST | `/admin/reviews/{review_id}/remove` | Remove |
| reviews (2.13) | POST | `/donations/{match_id}/reviews` | Create Review |
| reviews (2.13) | GET | `/organizations/{account_id}/reviews` | Organization Reviews |
| reviews (2.13) | POST | `/reviews/{review_id}/reports` | Report Review |
| tags (2.15) | POST | `/admin/accounts/{account_id}/tags/{code}/re-enable` | Re Enable |
| tags (2.15) | POST | `/admin/accounts/{account_id}/tags/{code}/revoke` | Revoke |
| tags (2.15) | GET | `/admin/tag-recommendations` | Recommendations |
| tags (2.15) | POST | `/admin/tag-recommendations/{rec_id}/approve` | Approve |
| tags (2.15) | POST | `/admin/tag-recommendations/{rec_id}/dismiss` | Dismiss |
| tags (2.15) | PUT | `/admin/tags/{code}` | Update Tag |
| tags (2.15) | GET | `/tags` | Tags |
| volunteering (2.16) | GET | `/admin/opportunities` | Admin List |
| volunteering (2.16) | GET | `/applications/mine` | My Applications |
| volunteering (2.16) | POST | `/applications/{application_id}/accept` | Accept |
| volunteering (2.16) | POST | `/applications/{application_id}/reject` | Reject |
| volunteering (2.16) | POST | `/applications/{application_id}/withdraw` | Withdraw |
| volunteering (2.16) | GET | `/opportunities` | Browse |
| volunteering (2.16) | POST | `/opportunities` | Create |
| volunteering (2.16) | GET | `/opportunities/mine` | Mine |
| volunteering (2.16) | GET | `/opportunities/{opportunity_id}` | Get |
| volunteering (2.16) | PATCH | `/opportunities/{opportunity_id}` | Update |
| volunteering (2.16) | GET | `/opportunities/{opportunity_id}/applications` | Applications |
| volunteering (2.16) | POST | `/opportunities/{opportunity_id}/applications` | Apply |
| volunteering (2.16) | POST | `/opportunities/{opportunity_id}/cancel` | Cancel |
| volunteering (2.16) | POST | `/opportunities/{opportunity_id}/complete` | Complete |

## Database tables (61)

Generated from the SQLAlchemy models. Details per table are in the migrations (`backend/alembic/versions/`).

| Table | Columns | Foreign keys | Indexes |
|---|---|---|---|
| `account` | 26 | 2 | 1 |
| `account_status_log` | 9 | 1 | 1 |
| `admin_action_log` | 8 | 1 | 1 |
| `ai_extraction` | 12 | 1 | 3 |
| `application` | 14 | 2 | 4 |
| `application_status_log` | 9 | 1 | 1 |
| `arrangement` | 19 | 2 | 0 |
| `arrangement_log` | 10 | 2 | 1 |
| `auth_session` | 7 | 1 | 1 |
| `deferred_pair` | 9 | 3 | 2 |
| `device_token` | 8 | 2 | 1 |
| `donation_match` | 46 | 5 | 7 |
| `donation_outcome` | 6 | 1 | 0 |
| `donation_progress` | 17 | 1 | 0 |
| `draft_field_hint` | 3 | 1 | 0 |
| `draft_item` | 3 | 2 | 1 |
| `email_outbox` | 13 | 1 | 1 |
| `generated_report` | 17 | 2 | 3 |
| `handoff_confirmation` | 9 | 2 | 1 |
| `handoff_contact` | 5 | 1 | 0 |
| `impact_factor` | 10 | 1 | 1 |
| `job` | 10 | 0 | 1 |
| `match_status_log` | 10 | 1 | 1 |
| `matching_retry_state` | 7 | 0 | 0 |
| `matching_run` | 12 | 0 | 2 |
| `matching_setting_log` | 7 | 1 | 0 |
| `matching_settings` | 13 | 0 | 0 |
| `message` | 7 | 2 | 2 |
| `notification` | 15 | 1 | 3 |
| `offer` | 23 | 2 | 3 |
| `offer_edit` | 6 | 1 | 1 |
| `offer_edit_change` | 5 | 1 | 1 |
| `offer_photo` | 5 | 2 | 1 |
| `offer_status_log` | 9 | 1 | 1 |
| `offer_window` | 6 | 1 | 1 |
| `opportunity` | 20 | 1 | 3 |
| `opportunity_edit` | 6 | 2 | 1 |
| `opportunity_status_log` | 9 | 1 | 1 |
| `password_reset_token` | 7 | 1 | 1 |
| `placement` | 11 | 3 | 2 |
| `platform_setting_log` | 7 | 1 | 0 |
| `platform_settings` | 28 | 0 | 0 |
| `profile_change_request` | 13 | 3 | 2 |
| `rate_limit_counter` | 3 | 0 | 0 |
| `report` | 13 | 3 | 4 |
| `report_note` | 5 | 2 | 1 |
| `report_status_log` | 9 | 1 | 1 |
| `request` | 22 | 1 | 3 |
| `request_edit` | 5 | 1 | 1 |
| `request_edit_change` | 5 | 1 | 1 |
| `request_match_entry` | 11 | 2 | 2 |
| `request_status_log` | 9 | 1 | 1 |
| `request_window` | 6 | 1 | 1 |
| `review` | 18 | 3 | 3 |
| `review_moderation_log` | 8 | 2 | 1 |
| `stored_file` | 8 | 1 | 0 |
| `tag` | 11 | 0 | 0 |
| `tag_assignment` | 10 | 4 | 2 |
| `tag_reassessment_run` | 6 | 0 | 1 |
| `tag_recommendation` | 9 | 4 | 3 |
| `tag_revocation` | 8 | 4 | 2 |

## Configuration (environment variable names only)

Read from the environment or `backend/.env` (`backend/app/core/config.py`). Upper-case the name:

`ENV`, `DATABASE_URL`, `TEST_DATABASE_URL`, `AI_PROVIDER`, `ANTHROPIC_API_KEY`, `AI_MODEL`, `AI_EXTRACT_TIMEOUT_SECONDS`, `EXTRACTION_STUCK_SECONDS`, `EXTRACTION_LEASE_SECONDS`, `CORS_ORIGINS`, `FILE_STORAGE_DIR`, `LOG_LEVEL`, `RATE_LIMIT_PER_MINUTE`, `WORKER_POLL_SECONDS`, `JOB_LEASE_SECONDS`, `JOB_MAX_ATTEMPTS`, `PUSH_PROVIDER`, `FCM_CREDENTIALS_FILE`, `EMAIL_PROVIDER`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_STARTTLS`, `SMTP_FROM`, `NOTIFICATION_MAX_ATTEMPTS`, `NOTIFICATION_BATCH_SIZE`

Business values (time limits, weights, thresholds) are not here: they live in the settings tables and are edited by an administrator.

## Third-party services

| Service | Used for | State |
|---|---|---|
| Anthropic API | reading an offer description, comparing item types, explaining a match | not connected (no key). Stub/demo provider in use |
| Firebase Cloud Messaging | push notifications | not connected (no Firebase project). `LOG` provider in use |
| SMTP server | account emails and password reset | Mailpit locally. No real mail provider chosen |
| OpenStreetMap tiles | the map pin picker in the app | used directly from the public tile server |
| Google Fonts | the app downloads its fonts at first run | used |

## How it is built and deployed

- Local: `docker compose up -d db`, then the commands in `README.md` (backend, worker, app).
- CI builds and tests on every pull request. It also builds two Android files (demo and live).
- **There is no deployment.** No server hosts the API. The only published thing is the demo site on GitHub Pages.
