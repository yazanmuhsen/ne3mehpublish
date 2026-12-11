# Traceability

Every requirement ID → where it is built → the test that proves it. Updated in STEP 7 of each module.

Paths: `b/` = `backend/`, `m/` = `mobile/`. Tests: backend `b/tests/…::test_…`, mobile `m/test/…` (test name).

## Module 0 — Foundation

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| GR-01 | 0 | BUILT | b/app/core/permissions.py, b/app/core/auth/service.py, m/lib/core/router.dart, m/lib/features/auth/screens/status_screen.dart | b/tests/core/test_permissions.py::test_gr_01_*, test_auth.py::test_gr_01_*; m/test/auth_flow_test.dart (pending/rejected status screen), core_test.dart (GR-01 routing rules) | |
| GR-02 | 0 | BUILT | b/app/core/permissions.py | b/tests/core/test_permissions.py::test_gr_02_* (one per step + order) | |
| GR-03 | 0 | BUILT | b/app/core/permissions.py (authenticate, lock_account_for_update) | test_auth.py::test_gr_03_*, test_ac_ovam_38_* | |
| GR-04 | 0 | BUILT | b/app/core/errors.py, b/app/core/body_limit.py, b/app/main.py, m/lib/core/api/api_exception.dart | test_errors.py::test_gr_04_*, test_sd_13_4_*; m/test/core_test.dart (GR-04 error parsing) | field codes per Q-04; 64 KB limit per Q-10 |
| GR-05 | 0 | BUILT | b/app/core/clock.py | test_core_misc.py::test_gr_05_* | |
| GR-06 | 0 | BUILT | b/app/core/db.py (unit_of_work, lock_in_order) | test_core_misc.py::test_gr_06_* | |
| GR-07 | 0 | BUILT | b/app/core/jobs/*, b/app/core/db.py (after_commit), b/app/worker.py | test_jobs.py::test_gr_07_*, test_core_misc.py::test_gr_07_* | |
| GR-08 | 0 | BUILT (helpers) | b/app/core/db.py (conditional_update, check_expected_version, Versioned) | test_core_misc.py::test_gr_08_*, test_auth.py::test_gr_08_* | used by modules |
| GR-09 | 0 | POSTPONED | — | — | no time-based entity yet; pattern = SD §6.4, first used by 2.2 |
| GR-10 | 0 | BUILT | b/app/core/audit.py, b/app/core/migration_ops.py | test_core_misc.py::test_gr_10_*, test_fr_am_04_* | append-only by trigger |
| GR-11 | 0 | BUILT (part) | no delete paths; RESTRICT FKs | test_core_misc.py::test_gr_10_log_tables_are_append_only | |
| GR-12 | 0 | BUILT | b/app/core/files.py | test_files.py::test_gr_12_* | store-then-commit (brief §11) |
| GR-13 | 0 | BUILT (types) | b/app/core/schemas.py (Page, PAGE_SIZE) | — | no list endpoint yet; tested with the first list (2.1/2.2) |
| GR-14 | 0 | BUILT | b/app/core/schemas.py (TrimmedStr, Reason) | test_errors.py::test_gr_14_* | |
| GR-15 | 0 | POSTPONED | — | — | no email in the foundation → 2.1 |
| GR-16 | 0 | BUILT (part) | b/app/core/ai/interface.py | — | masking → 2.3, admin threads → 2.6 |
| Part I §6 | 0 | BUILT | b/alembic/versions/0001_core.py, b/app/core/settings.py | test_settings.py::test_part1_s6_*, test_nfr_main_02_* | |
| PFR-OVAM-01.3 | 0 | BUILT (part) | account email unique + lowercase CHECK | test_auth.py::test_pfr_ovam_01_3_* | |
| FR-OVAM-04 | 0 | BUILT (part) | b/app/core/auth/* | test_auth.py::test_fr_ovam_04_* | lockout + reset → 2.1 |
| AC-OVAM-38 | 0 | BUILT | permissions.authenticate; m auth_controller | test_auth.py::test_ac_ovam_38_*; m/test/auth_flow_test.dart (AC-OVAM-38) | also checked live in the web build |
| FR-BIA-01 | 0 | BUILT | m/lib/l10n/app_ar.arb, app_en.arb, m/lib/core/l10n/error_messages.dart | m/test/auth_flow_test.dart (Arabic/English messages) | |
| FR-BIA-02 | 0 | BUILT | m/lib/app.dart (locale → direction) | m/test/auth_flow_test.dart (LTR/RTL) | |
| FR-BIA-03 | 0 | BUILT | m/lib/core/l10n/language.dart, settings_sheet.dart; b PUT /me/language | test_auth.py::test_fr_bia_03_*; m/test/auth_flow_test.dart (language group) | |
| FR-BIA-04 | 0 | POSTPONED (part) | account.language stored | — | notifications → 2.8 |
| BR-BIA-01 | 0 | BUILT | m/lib/core/l10n/digits.dart, formatters.dart | m/test/core_test.dart (BR-BIA-01 digits), auth_flow_test.dart (home date) | |
| NFR-SEC-01 | 0 | BUILT | b/app/core/auth/passwords.py (Argon2id) | test_app.py::test_seeded_accounts_can_log_in | |
| NFR-SEC-03 | 0 | BUILT | = GR-02 | = GR-02 | |
| NFR-SEC-04 | 0 | BUILT | permissions.authenticate (setting session_idle_minutes) | test_auth.py::test_nfr_sec_04_* | |
| NFR-SEC-06 | 0 | BUILT | = GR-12 | = GR-12 | |
| NFR-SEC-07 | 0 | BUILT | passwords.py, token_store.dart | test_auth.py::test_nfr_sec_07_* | |
| NFR-REL-04 | 0 | BUILT | = GR-06 | test_core_misc.py::test_gr_06_multi_record_change_commits_all_or_nothing | |
| NFR-REL-05 | 0 | BUILT | b/app/core/ai/stub.py | test_core_misc.py::test_nfr_rel_05_* | |
| NFR-USAB-03 | 0 | BUILT | error_messages.dart | m/test/auth_flow_test.dart (error messages) | |
| NFR-USAB-04/05 | 0 | BUILT | screens | m/test/auth_flow_test.dart (accessibility group) | real screen-reader test = Part VI / X-07 |
| NFR-COMP-01/02 | 0 | BUILT | android minSdk 29, iOS 16.0 | — | config only |
| NFR-DATA-02/03 | 0 | BUILT | = GR-10 | = GR-10 | |
| NFR-MAIN-01/02/03 | 0 | BUILT | folders; settings tables; b/app/core/logging.py | test_errors.py::test_gr_04_request_id_echoed | |
| NFR-SEC-02, SEC-05, PERF-*, REL-01..03, SCAL-*, AIQ-* | 0 | POSTPONED | — | — | deployment / 2.1 / measured later (brief §2) |

## Module 2.1 — OVAM

Paths: `O/` = `backend/app/modules/ovam/`. Backend tests in `b/tests/ovam/`: **RL** = test_register_login.py, **PR** = test_profile.py, **AD** = test_admin.py, **JB** = test_jobs.py. **W** = `m/test/ovam_screens_test.dart` (MockRepository). **LIVE** = `m/test_live/ovam_api_live_test.dart` (ApiRepositories against a running backend, run by hand).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| PFR-OVAM-01.1 | 2.1 | BUILT | one account = one login (no sub-users) | PR::test_ac_ovam_32_* | FR-OVAM-07 removed (D-01) |
| PFR-OVAM-01.2 | 2.1 | BUILT | O/service.py register (role/status never from the client); b/app/admin.py owner CLI | RL::test_ac_ovam_06_* | |
| PFR-OVAM-01.3 | 2.1 | BUILT | uq_account_email, lowercase CHECK | RL::test_ac_ovam_01_*, test_ac_ovam_42_*, test_br_ovam_14_simultaneous_*; AD::test_ac_ovam_28_* | |
| PFR-OVAM-01.4 | 2.1 | BUILT | O/service.py _org_target, admin_accounts, public_profile | AD::test_ac_ovam_39_*; W AC-OVAM-39 | |
| FR-OVAM-01.1–01.5 | 2.1 | BUILT | O/router.py (1), O/service.py register, b/app/core/files.py receive_form; m register_screen, map_picker_screen | RL::test_ac_ovam_01..06_*; W AC-OVAM-01/42, 02, 04, 05, 43, 46; LIVE demo 1 | |
| FR-OVAM-02.1–02.7 | 2.1 | BUILT | O/service.py admin_accounts, admin_account, admin_account_action, resubmit; m admin_queue, admin_account, status_screen | AD::test_ac_ovam_07/08/09/11_*; PR::test_ac_ovam_10_*; W AC-OVAM-07..11; LIVE demo 2 | "within 1 minute" delivery → 2.8 |
| FR-OVAM-03.1–03.2 | 2.1 | BUILT | b/app/core/permissions.py status gate; m router authRedirect | PR::test_ac_ovam_12_*, test_ac_ovam_48_*, test_br_ovam_03_* | real feature endpoints → 2.2, 2.4, 2.16 |
| FR-OVAM-03.3 | 2.1 | BUILT (core) | access(org_types=…) | PR::test_ac_ovam_13_* (stand-in) | AC-OVAM-13 on real offer/request endpoints → 2.2, 2.4 |
| FR-OVAM-04.1–04.7 | 2.1 | BUILT | O/service.py login, request/confirm_password_reset; core permissions.authenticate; m login, reset_screens | RL::test_ac_ovam_14..20_*; AD::test_ac_ovam_38_*; W AC-OVAM-14, 16, 17, 38 | |
| FR-OVAM-05.1–05.5 | 2.1 | BUILT | O/service.py update_profile, replace_logo, change requests, public_profile; m profile, edit_profile, change_request, organization, admin_change_request; logo_avatar.dart | PR::test_ac_ovam_21..23_*, 33..36_*, 40_*; W AC-OVAM-21, 23, 33..35; LIVE demo 1 | |
| FR-OVAM-06.1–06.6 | 2.1 | BUILT | O/service.py admin_account_action (one transaction) | AD::test_ac_ovam_24..28_*, 30_*, 37_*; W AC-OVAM-26, 37, 47; LIVE demo 1 | |
| FR-OVAM-07 | 2.1 | REMOVED | — | PR::test_ac_ovam_32_* | D-01 |
| BR-OVAM-01 | 2.1 | BUILT | b/app/core/auth/models.py CATEGORY_TYPE, CHECKs | RL::test_br_ovam_01_*; PR::test_ac_ovam_10_* | |
| BR-OVAM-02 | 2.1 | BUILT | O/service.py _ACTIONS + conditional_update | AD::test_br_ovam_02_*, test_ac_ovam_30_* | |
| BR-OVAM-03 | 2.1 | BUILT | O/service.py _editable; status gate | PR::test_br_ovam_03_*, test_ac_ovam_21_pending_* | |
| BR-OVAM-04 | 2.1 | BUILT | O/validation.py | RL::test_br_ovam_04_*, test_ac_ovam_05_* | |
| BR-OVAM-05 | 2.1 | BUILT | O/service.py login/reset; platform settings | RL::test_ac_ovam_15..17_*, test_br_ovam_05_* | |
| BR-OVAM-06 | 2.1 | BUILT | O/service.py public_profile, account_is_active | PR::test_ac_ovam_23_*, test_br_ovam_06_* | tags → 2.15, rating → 2.13 (stubs) |
| BR-OVAM-07 | 2.1 | BUILT (stubs) | O/service.py → O/stubs.py notify / send_account_email (after commit) | AD::test_br_ovam_07_*, test_ac_ovam_27_*; PR::test_ac_ovam_35_* | delivery → 2.8 |
| BR-OVAM-08 | 2.1 | BUILT (part) | participant_count | RL::test_br_ovam_08_*, test_ac_ovam_04_* | minimum of 5 → 2.16 |
| BR-OVAM-09 | 2.1 | BUILT | b/app/core/files.py | PR::test_ac_ovam_29_*, test_ac_ovam_41_*; RL::test_br_ovam_09_* | |
| BR-OVAM-10 | 2.1 | BUILT | O/service.py update_profile | PR::test_br_ovam_10_* | |
| BR-OVAM-11 | 2.1 | BUILT | status logs + admin_action_log (append-only) | AD::test_br_ovam_11_*, test_ac_ovam_31_* | |
| BR-OVAM-12 | 2.1 | BUILT | O/models.py ProfileChangeRequest (one pending), O/service.py | PR::test_ac_ovam_33..36_*, test_br_ovam_12_*; AD::test_ac_ovam_37_* | |
| BR-OVAM-13 | 2.1 | BUILT | admin_shape CHECK; b/app/admin.py | AD::test_br_ovam_13_*, test_ac_ovam_39_* | |
| BR-OVAM-14 | 2.1 | BUILT | conditional updates, unique constraints | RL::test_br_ovam_14_*; AD::test_br_ovam_14_*, test_ac_ovam_11_*; PR::test_ac_ovam_36_*, test_br_ovam_14_*; W AC-OVAM-11, 44 | |
| AC-OVAM-43..47 | 2.1 | BUILT | m register_screen, form_kit.dart, admin_dialogs.dart | W AC-OVAM-43, 44, 45, 46, 47, 09/47 | app behavior |
| NFR-SEC-05 | 2.1 | BUILT | lockout | RL::test_ac_ovam_16_* | |
| SD ED-13 | 2.1 | BUILT | O/rate_limit.py | RL::test_sd_ed_13_* | |
| SR-08 (exposed) | 2.1 | BUILT | O/service.py account_is_active, active_account_clause | JB::test_sr_08_* | used by 2.2, 2.4, 2.5, 2.16 |
| Housekeeping (brief §7) | 2.1 | BUILT | O/jobs.py | JB::test_housekeeping_*, test_ac_ovam_38_*_after_housekeeping_* | |
| GR-13 | 2.1 | BUILT | admin lists, 20 per page | AD::test_ac_ovam_07_*; PR::test_br_ovam_12_admin_lists_* | completes the foundation row |
| GR-15 | 2.1 | BUILT (stub) | O/stubs.py send_account_email (account events + reset only) | AD::test_br_ovam_07_*; RL::test_ac_ovam_17_* | SMTP delivery → 2.8 |

## Module 2.8 — NA

Paths: `N/` = `backend/app/modules/na/`. Backend tests in `b/tests/na/`: **NT** = test_notify.py, **EP** = test_endpoints.py, **SD** = test_senders.py, **OE** = test_ovam_events.py. **W8** = `m/test/na_screens_test.dart` (MockRepository). **LIVE8** = `m/test_live/na_api_live_test.dart` (run by hand against a backend + worker).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| PFR-NA-01 | 2.8 | BUILT | N/router.py (N1), N/service.py register_device / remove_*; N/senders.py; N/providers.py (FCM v1); core auth logout hook; m features/na (push_service, firebase_push_service, na_providers PushCoordinator), MainActivity channel | EP::test_pfr_na_01_*, test_q_15_*; SD::test_pfr_na_01_*, test_ed_07_*; OE::test_demo_*; W8 PFR-NA-01 (4) | iOS push needs an Apple account (Q-17); real FCM needs the Firebase project (Q-17) |
| FR-NA-01, FR-NA-06 | 2.8 | BUILT | N/events.py channels | NT::test_gr_15_fr_na_01_fr_na_06_*, test_fr_na_01_* | |
| FR-NA-02 | 2.8 | BUILT | N/service.py notify (write time), N/senders.py (send time), ovam suspension removes devices | NT::test_fr_na_02_*; SD::test_fr_na_02_*; OE::test_fr_na_02_*; W8 FR-NA-02 | |
| FR-NA-03 | 2.8 | BUILT (engine) / POSTPONED (03.1) | dedupe extra for reminders | NT::test_fr_na_03_ed_12_* | collection reminders (24 h, 2 h) are scheduled by 2.7 |
| FR-NA-04 | 2.8 | BUILT | params previous/new; ovam change-request decision; app notification_text.dart | NT::test_fr_na_04_1_*; OE::test_fr_na_04_1_*; W8 FR-NA-04.1 | later change events fill it the same way |
| FR-NA-05 | 2.8 | BUILT | N/router.py N2–N4; m notification_center_screen.dart, notification_bell.dart | EP::test_fr_na_05_*, test_gr_13_*, test_gr_02_*; W8 FR-NA-05 (6); LIVE8 | |
| Event catalogue, D-34 | 2.8 | BUILT | N/events.py EventCode (49), m event_titles.dart (46 in-app), N/catalogue_text.py | NT::test_d_34_* (incl. app ↔ backend match); W8 FR-BIA-04 | Q-16 |
| NFR-PERF-05 | 2.8 | BUILT | worker pollers every 2 s (b/app/core/jobs/pollers.py, b/app/worker.py) | SD::test_nfr_perf_05_* | |
| FR-BIA-04 | 2.8 | BUILT | N/templates.py (push + email, AR/EN, at send time); app ARB | SD::test_fr_bia_04_*, test_gr_15_account_email_sent_in_the_recipients_language; b/tests/ovam/test_admin.py::test_br_ovam_07_*; W8 FR-BIA-04 | |
| GR-07 | 2.8 | BUILT | outbox rows in the business transaction; senders in their own | NT::test_gr_07_*; SD::test_gr_07_*; b/tests/ovam/test_admin.py::test_ac_ovam_37_failed_* | |
| GR-15 | 2.8 | BUILT | N/service.py send_account_email; N/providers.py SMTP; Mailpit in docker-compose.yml | NT::test_gr_15_*; SD::test_gr_15_*; OE::test_gr_15_* | |
| SD §12.3 back-off, ED-07, ED-12 | 2.8 | BUILT | N/senders.py; unique (recipient, dedupe_key) | SD::test_sd_12_3_*, test_ed_07_*, test_backoff_schedule; NT::test_fr_na_03_ed_12_*, test_ed_12_* | |
| NFR-SEC-07 (reset link) | 2.8 | BUILT | N/senders.py _scrubbed | SD::test_nfr_sec_07_*, test_sd_12_3_email_retries_then_failed_and_scrubbed | |
| BR-OVAM-07 (2.1) | 2.8 | BUILT (stubs replaced) | b/app/modules/ovam/service.py → app.modules.na | OE::*; b/tests/ovam/test_admin.py::test_br_ovam_07_*, test_ac_ovam_27_* | completes the 2.1 row "BUILT (stubs)" |

## Module 2.2 — DCM

Paths: `D/` = `backend/app/modules/dcm/`. Backend tests in `b/tests/dcm/`: **CR** = test_create.py, **EC** = test_edit_cancel.py, **SM** = test_status_machine.py, **RP** = test_read_photos_expiry.py. **W2** = `m/test/dcm_screens_test.dart` (MockRepository). **LIVE2** = `m/test_live/dcm_api_live_test.dart` (by hand, against a running backend).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-DCM-01 | 2.2 | BUILT | D/router.py (POST /offers), D/service.py create, D/transitions.py log_created; m offer_form_screen.dart | CR::test_fr_dcm_01_*, test_gr_08_*, test_gr_02_*; W2 FR-DCM-01; LIVE2 | idempotent per client_request_id (01.4) |
| FR-DCM-02 | 2.2 | BUILT | D/rules.py check_offer; m offer_rules.dart (quick feedback) | CR::test_fr_dcm_02_*, test_part1_s5_whole_*; W2 FR-DCM-02 (3), rules tests | field codes per Q-19; end on or after start, same-day allowed (Q-20, migration 0017; test_fr_dcm_02_5_same_day_offer_allowed_q_20) |
| FR-DCM-03 | 2.2 | BUILT | D/rules.py windows; D/transitions.py replace_windows; m window editor | CR::test_fr_dcm_03_*, test_part1_s5_*; EC::test_part1_s5_*; W2 Part I §5 | |
| FR-DCM-04 | 2.2 | BUILT | D/service.py update, cancel; m offer_form_screen.dart, offer_detail_screen.dart | EC::test_fr_dcm_04_*, test_gr_08_*; W2 FR-DCM-04 (4), GR-08 (2); LIVE2 | 04.2 REMOVED |
| FR-DCM-05 | 2.2 | BUILT | D/transitions.py (all moves), D/rules.py validate_offer_for_publish | SM::test_br_dcm_09_*, test_fr_dcm_05_*, test_gr_10_*, test_sd_6_* | |
| FR-DCM-06 | 2.2 | BUILT | D/rules.py effective_status, is_matchable, active_offer_clause; D/jobs.py | RP::test_fr_dcm_06_*, test_ac_dcm_40_*; W2 AC-DCM-40, GR-09 rule | hourly at :05 Amman (daily pass + catch-up) |
| FR-DCM-07 | 2.2 | BUILT | D/service.py add/remove_photo, photo_file; m offer_detail_screen.dart | RP::test_fr_dcm_07_*, test_gr_12_*; W2 FR-DCM-07 (2); LIVE2 | |
| PFR-DCM-01 | 2.2 | BUILT | D/service.py list_mine, detail, history; D/views.py; m my_offers, offer_detail, offer_history screens | RP::test_pfr_dcm_01_*, test_gr_13_*; W2 PFR-DCM-01 (3) | |
| PFR-DCM-02 | 2.2 | BUILT (rule + photo file) | D/rules.py offer_visibility, D/views.py offer_public_out | RP::test_pfr_dcm_02_* | browse endpoints → 2.5 (PFR-AIDM-03) |
| BR-DCM-09 T1–T14 | 2.2 | BUILT | D/transitions.py | SM::* | T2–T4 used by 2.3, T5 by 2.5, T8/T10–T14 by 2.7 |
| AC-DCM-22 | 2.2 | BUILT | D/service.py update (P2 in the transaction, outbox) | EC::test_ac_dcm_22_* (2) | P2 is a stub until 2.5 |
| AC-DCM-27 | 2.2 | BUILT | row lock + conditional update (T5) | EC::test_ac_dcm_27_* | two connections at one barrier |
| AC-DCM-40 | 2.2 | BUILT | effective status everywhere | EC::test_ac_dcm_40_*, RP::test_ac_dcm_40_*; W2 AC-DCM-40 | |
| GR-11 (offers) | 2.2 | BUILT | windows/photos kept with removed_at; only Drafts deleted | EC::test_gr_11_*; SM::test_br_dcm_09_t2_t3_t4_* | |

## Module 2.4 — CNM

Paths: `C/` = `backend/app/modules/cnm/`. Backend tests in `b/tests/cnm/`: **CRR** = test_create_read.py, **ECL** = test_edit_close.py, **LG** = test_ledger.py, **EV** = test_expiry_visibility.py. **W4** = `m/test/cnm_screens_test.dart` (MockRepository). **LIVE4** = `m/test_live/cnm_api_live_test.dart` (by hand, against a running backend).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-CNM-01 | 2.4 | BUILT | C/router.py (POST /requests), C/service.py create, C/transitions.py log_created; m request_form_screen.dart | CRR::test_fr_cnm_01_* (2), test_gr_08_*; W4 FR-CNM-01; LIVE4 | directly OPEN; idempotent per client_request_id; TR4 via P8 stub |
| FR-CNM-02 | 2.4 | BUILT | C/rules.py check_request; m request_rules.dart | CRR::test_fr_cnm_02_* (2); W4 FR-CNM-02 (2) | optional item name 2–100; 02.2 REMOVED |
| FR-CNM-03 | 2.4 | BUILT | C/rules.py windows, C/transitions.py replace_windows; m request_form_screen.dart (location prefilled, switches, windows) | CRR::test_fr_cnm_03_* (2); ECL::test_gr_11_*; W4 FR-CNM-02 rule test | windows limited by needed-by only (C6) |
| FR-CNM-04 | 2.4 | BUILT | C/service.py update, close; m request_form_screen.dart, request_detail_screen.dart | ECL::test_fr_cnm_04_* (10), test_gr_08_* (3), test_gr_14_*; W4 FR-CNM-03/05, AC-CNM-43/46/49 screens, GR-08; LIVE4 | FIELD_LOCKED / QUANTITY_BELOW_MATCHED as field codes (C2); T3; P3 stub |
| FR-CNM-05 | 2.4 | BUILT | C/ledger.py, C/transitions.py T2/T4/T5, migration 0006 deferred trigger | LG::test_fr_cnm_05_* (8) | remaining = Q − M; CLOSED/EXPIRED keep their status |
| FR-CNM-06 | 2.4 | BUILT | C/rules.py (urgency, needed_by, open_until); m urgency selector | CRR::test_fr_cnm_06_* (2); W4 FR-CNM-01, FR-CNM-02 | default LOW |
| PFR-CNM-01 | 2.4 | BUILT | C/service.py list_mine, detail, history; C/views.py; m my_requests, request_detail, request_history screens | CRR::test_pfr_cnm_01_* (2), test_gr_13_*; W4 PFR-CNM-01 (2) | administrators read any request |
| PFR-CNM-02 | 2.4 | BUILT (rule) | C/rules.py request_visibility, request_public_out | EV::test_pfr_cnm_02_visibility; CRR::test_pfr_cnm_02_* | no Donator browse endpoint; used by 2.5 |
| PFR-CNM-03 | 2.4 | BUILT | C/rules.py effective_status, is_matchable, active_request_clause; C/jobs.py | EV::test_pfr_cnm_03_* (5); LG::test_pfr_cnm_03_*; W4 FR-CNM-06 / T8 | hourly at :10 Amman; MATCHED never expires |
| T1–T8 | 2.4 | BUILT | C/transitions.py | T1 CRR::test_fr_cnm_01_*; T2 LG::test_ac_cnm_46_*; T3 ECL::test_fr_cnm_04_t3_*; T4 LG::test_fr_cnm_05_t4_*; T5 LG::test_fr_cnm_05_t5_* (2); T6/T7 ECL::test_fr_cnm_04_t6_*, _t7_*; T8 EV::test_pfr_cnm_03_job_* | other moves → INVALID_STATUS |
| I2 / I3 / I4 | 2.4 | BUILT | C/ledger.py | LG::* | keyed by match id, idempotent, under the request lock; callers in 2.5/2.7 |
| AC-CNM-43 | 2.4 | BUILT | C/ledger.py apply_confirmed_match | LG::test_ac_cnm_43_*; W4 AC-CNM-43 (locks) | a different unit counts 0 |
| AC-CNM-46 | 2.4 | BUILT | C/ledger.py apply_confirmed_match (Q-22) | LG::test_ac_cnm_46_*, test_gr_06_two_confirmations_*; W4 AC-CNM-46 | a third confirmation → REQUEST_UNAVAILABLE |
| AC-CNM-49 | 2.4 | BUILT | C/ledger.py release_match | LG::test_ac_cnm_49_*; W4 AC-CNM-49 / T3 | release on CLOSED lowers M only |
| GR-10 / GR-11 (requests) | 2.4 | BUILT | append-only triggers; windows kept with removed_at | EV::test_gr_10_*; ECL::test_gr_11_* | |

## Module 2.3 — AIDIE

Paths: `A/` = `backend/app/modules/aidie/`, `AI/` = `backend/app/core/ai/`. Backend tests in `b/tests/aidie/`: **SM** = test_submit_masking.py, **WK** = test_worker.py, **DR** = test_drafts.py, **PV** = test_provider.py. **W3** = `m/test/aidie_screens_test.dart` (MockRepository). **LIVE3** = `m/test_live/aidie_api_live_test.dart` (by hand, against a running backend).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-AIDIE-01 | 2.3 | BUILT | A/router.py (POST /ai-extractions), A/service.py submit, A/jobs.py build_request; m describe_screen.dart | SM::test_fr_aidie_01_* (2), test_gr_08_*; W3 FR-AIDIE-01 (3); LIVE3 | 202 PROCESSING; verbatim; description codes as field codes (C2) |
| FR-AIDIE-02 | 2.3 | BUILT | A/validation.py, A/jobs.py create_drafts / record_result | WK::test_fr_aidie_02_* (4); W3 demo | one Draft per item, max 10, more_items_found; one savepoint |
| FR-AIDIE-03 | 2.3 | BUILT | A/service.py confirm_draft → 2.2 T.confirm_draft; m draft_review_screen.dart | DR::test_fr_aidie_03_* (3); W3 FR-AIDIE-03 (2); LIVE3 | same id, TR2 after commit, errors leave the Draft unchanged |
| FR-AIDIE-04 | 2.3 | BUILT | draft_field_hint; m aidie_labels.dart clarification | DR::test_fr_aidie_03_04_*; W3 AC-AIDIE-14, FR-AIDIE-04 (2) | hints AI_FILLED / NOT_STATED / AMBIGUOUS (C3, C8) |
| FR-AIDIE-05 | 2.3 | BUILT | A/service.py delete_draft; offer.ai_source_id FK RESTRICT | DR::test_fr_aidie_05_*; W3 FR-AIDIE-05; LIVE3 | description kept while an offer refers to it |
| FR-AIDIE-06 | 2.3 | BUILT | A/service.py save_draft / retry; A/jobs.py call_ai, _fail | WK::test_fr_aidie_06_* (5); DR::test_fr_aidie_06_*; PV::test_fr_aidie_06_* (2); W3 (3); LIVE3 | late answers ignored by attempt number |
| PFR-AIDIE-01 | 2.3 | BUILT | A/jobs.py poller + stuck check; A/router.py lists; m attention, my_drafts screens | SM::test_pfr_aidie_01_*; WK::test_pfr_aidie_01_* (4); DR::test_pfr_aidie_01_* (3); W3 (2) | owner-only; admins FORBIDDEN; restricted owner not notified (2.8) |
| BR-AIDIE-03 | 2.3 | BUILT | A/service.py discard / retry; A/jobs.py | WK::test_br_aidie_03_*; W3 BR-AIDIE-03 | not logged as donation statuses |
| BR-AIDIE-04 | 2.3 | BUILT | A/masking.py | SM::test_br_aidie_04_* | Western + Eastern Arabic digits; dates kept |
| BR-AIDIE-06 | 2.3 | BUILT | A/validation.py | WK::test_br_aidie_06_*; PV::test_br_aidie_06_* | never rounded; expiry only food / empty category |
| AC-AIDIE-05 | 2.3 | BUILT | A/masking.py, A/jobs.py build_request | SM::test_ac_aidie_05_* | |
| AC-AIDIE-14 | 2.3 | BUILT | A/validation.py | WK::test_ac_aidie_14_*; W3 AC-AIDIE-14 | |
| AC-AIDIE-18 | 2.3 | BUILT | A/jobs.py record_result (savepoint) | WK::test_ac_aidie_18_* | |
| NFR-REL-05 | 2.3 | BUILT | AI/stub.py default; manual form untouched | WK::test_nfr_rel_05_*; PV::test_nfr_rel_05_* | |
| NFR-PRIV-04 / GR-16 | 2.3 | BUILT | ExtractRequest fields; A/masking.py | SM::test_nfr_priv_04_* | |
| NFR-AIQ-02 | 2.3 | BUILT | Drafts excluded by 2.2 lists, admin and matching | DR::test_nfr_aiq_02_* | |
| NFR-PERF-03 | 2.3 | SET UP / NOT MEASURED | worker poll 1 s; 15 s limit (ED-21) | WK::test_pfr_aidie_01_worker_and_stuck_check_are_registered | provider latency needs a key: `scripts/aidie_accuracy.py` reports p95 |
| NFR-AIQ-01 | 2.3 | PARTIAL | `b/tests/aidie/data/extraction_sample.json` (20 AR + 20 EN), `b/scripts/aidie_accuracy.py` | — | the paid run waits for an API key (Q-25); full 100 + 100 set is pre-launch |
| Q-25 provider | 2.3 | BUILT | AI/anthropic_provider.py | PV::test_q_25_* (3) | `claude-opus-5-5`, closed JSON schema, refusal fallbacks |

## Module 2.5 — AIDM

Paths: `M/` = `backend/app/modules/aidm/`. Backend tests in `b/tests/aidm/`: **SR** = test_scoring_runs.py, **AC** = test_accept_confirm.py, **RS** = test_reads_settings.py, **TR** = test_triggers.py, **PV** = test_provider.py. **W5** = `m/test/aidm_screens_test.dart` (MockRepository). **LIVE5** = `m/test_live/aidm_api_live_test.dart` (by hand, uvicorn + worker).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-AIDM-01 | 2.5 | BUILT | M/internal.py request_matching (P8), M/engine.py runs, M/jobs.py; 2.1/2.2/2.4 stub delegates | SR::test_fr_aidm_01_* (5); TR::test_fr_aidm_01_* (4); LIVE5 | one QUEUED run per target; ≤ 5 attempts |
| FR-AIDM-02 | 2.5 | BUILT | M/scoring.py, M/engine.py gather/evaluate | SR::test_fr_aidm_02_* (4) | bounding box first; S = 1 upper bound before the AI |
| FR-AIDM-03 | 2.5 | BUILT | M/scoring.py, M/engine.py decide/save_proposal, M/explain.py, M/service.py rankings | SR::test_fr_aidm_03_* (4); RS::test_fr_aidm_03_* (3); W5 (2) | stale pair discarded and re-run (C14); explanation C5 |
| FR-AIDM-04 | 2.5 | BUILT | M/engine.py run_pairs / process_run | SR::test_fr_aidm_04_* (2); RS::test_pfr_aidm_04_a_new_minimum_* | grouped MATCH_PROPOSED per account per run |
| FR-AIDM-05 | 2.5 | BUILT | M/internal.py P1–P4 | AC::test_fr_aidm_05_* (4); SR::test_fr_aidm_05_* | rejected/expired blocked; cancelled may return |
| FR-AIDM-06 | 2.5 | BUILT | M/service.py accept/reject; M/internal.py effective status; M/engine.py expire_matches | AC::test_fr_aidm_06_* (8); W5 (4); LIVE5 | C7 tie = EXPIRED |
| FR-AIDM-07 | 2.5 | BUILT | M/service.py accept (one transaction); I2 via 2.4 ledger; T5 via 2.2 | AC::test_fr_aidm_07_* (6); W5; LIVE5 | competitors COMPETING_OFFER_MATCHED / REQUEST_FULLY_COVERED; TR7 |
| AC-AIDM-117 | 2.5 | BUILT | M/scoring.py | SR::test_ac_aidm_117_* | 50.00 proposed, 49.98 not |
| AC-AIDM-118 | 2.5 | BUILT | M/engine.py decide/defer/deferred_tick/retry_deferred | SR::test_ac_aidm_118_exact_figures | |
| AC-AIDM-119 | 2.5 | BUILT | M/service.py accept | AC::test_ac_aidm_119_* (2) | two connections at the same moment |
| BR-AIDM-30 | 2.5 | BUILT | deferred_pair, matching_retry_state, M/engine.py | SR::test_br_aidm_30_* (4); PV::test_br_aidm_30_* (3) | waits 5/10/20/40/60; invalid ×3 → category-only (C1) |
| PFR-AIDM-01 | 2.5 | BUILT | M/views.py detail_out | RS::test_pfr_aidm_01_*; AC::test_gr_02_*; AC location test; W5 | no address/pin/contact before CONFIRMED |
| PFR-AIDM-02 | 2.5 | BUILT | M/service.py inbox/for_offer/for_request; m inbox_screen.dart, match_detail_screen.dart | RS::test_pfr_aidm_02_*; W5 (3) | C9 filters |
| PFR-AIDM-03 | 2.5 | BUILT | M/service.py browse; M/stubs.py tags/rating/placements; m browse_screen.dart | RS::test_pfr_aidm_03_* (2); W5 (2); LIVE5 | Verified + "No ratings yet" stubs (2.15/2.13); slot empty (2.14) |
| PFR-AIDM-04 | 2.5 | BUILT | M/service.py put_settings / settings_history; m matching_settings_screen.dart | RS::test_pfr_aidm_04_* (4); SR::test_pfr_aidm_04_*; W5 (2) | per-field log + AdminActionLog |
| PFR-AIDM-05 | 2.5 | BUILT | M/service.py admin_list / admin_detail; m AdminMatchesScreen | RS::test_pfr_aidm_05_*; W5; LIVE5 | read only |
| P1–P9 | 2.5 | BUILT | M/internal.py; ovam/dcm/cnm stubs.py now delegate | AC::test_fr_aidm_05_*, test_p6_p7_p9_*, test_fr_aidm_07_p5_* | P5 used by 2.6/2.7 later |
| TR1–TR9 | 2.5 | BUILT | callers in 2.1/2.2/2.3/2.4; M/service.py (TR7), M/internal.py (TR6), M/engine.py (TR9) | TR::* (4); AC TR6/TR7 asserts; SR AC-118 (TR9) | |
| NFR-REL-05 | 2.5 | BUILT | StubAi = AI down → FALLBACK proposals | TR::test_nfr_rel_05_*; core::test_nfr_rel_05_stub_same_type_is_the_ai_down | |
| NFR-PERF-04 | 2.5 | SET UP | worker poll 1 s; every-minute jobs | LIVE5 (proposals within seconds) | not load-tested |
| NFR-AIQ-03 | 2.5 | PARTIAL | `b/tests/aidm/data/same_type_sample.json` (20 AR + 20 EN pairs), `b/scripts/aidm_accuracy.py`, AI/anthropic_provider.py same_type | PV::* (4) | the paid run waits for the API key (Q-25) |
| Older file ACs | 2.5 | NOT APPLICABLE | — | — | the older 2.5 files don't exist (Q-27); built from the uploaded sources |

## Module 2.6 — DCC

Paths: `C/` = `backend/app/modules/dcc/`. Backend tests: **DC** = `b/tests/dcc/test_dcc.py`. **W6** = `m/test/dcc_screens_test.dart` (MockRepository). **LIVE6** = `m/test_live/dcc_api_live_test.dart` (by hand, uvicorn + worker).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-DCC-01 | 2.6 | BUILT | C/service.py messages / post_message; m donation_screen.dart | DC::test_fr_dcc_01_* (3), test_gr_08_*, test_gr_02_*; W6 (2); LIVE6 | NEW_MESSAGE; administrators post as "Administrator" + AdminActionLog |
| FR-DCC-02 | 2.6 | BUILT | C/service.py propose / accept / reject; m arrangement_form_screen.dart | DC::test_fr_dcc_02_* (5); W6 (3); LIVE6 | counter-proposal replaces; nobody accepts their own; prefill C11 |
| FR-DCC-03 | 2.6 | BUILT | handoff_contact; C/service.py set_contact, create_contacts (via 2.5 on_match_confirmed) | DC::test_fr_dcc_03_* (2), test_c1_*; W6; LIVE6 | HANDOFF_CONTACT_REQUIRED; phone BR-OVAM-04 |
| FR-DCC-04 | 2.6 | BUILT | arrangement agreed_* kept; arrangement_log | DC::test_fr_dcc_04_*, test_ac_dcc_03_*; W6 | only while Matched |
| FR-DCC-05 | 2.6 | BUILT | message append-only trigger (0009) | DC::test_fr_dcc_05_* | |
| FR-DCC-06 | 2.6 | BUILT | report, report_status_log; C/stubs.py report_filed (→ 2.11) | DC::test_fr_dcc_06_* (2); W6; LIVE6 | one unresolved per reporter; REPORT_RECEIVED |
| AC-DCC-01 | 2.6 | BUILT | C/service.py _donation, post_message | DC::test_d_19_*, test_ac_dcc_01_* (2); W6; LIVE6 | |
| AC-DCC-02 | 2.6 | BUILT | C/service.py admin_may_read | DC::test_ac_dcc_02_* (2); W6; LIVE6 | |
| AC-DCC-03 | 2.6 | BUILT | C/service.py propose (ARRANGEMENT_CHANGED with previous/new) | DC::test_ac_dcc_03_*; W6; LIVE6 | reminders themselves are 2.7 (C14) |
| D-19…D-22 | 2.6 | BUILT | as above | as above | D-21 not tied to windows: DC::test_fr_dcc_02_not_in_the_past_* |

## Module 2.7 — THC

Paths: `H/` = `backend/app/modules/thc/`. Backend tests: **TH** = `b/tests/thc/test_thc.py`. **W7** = `m/test/thc_screens_test.dart` (MockRepository). **LIVE7** = `m/test_live/thc_api_live_test.dart` (by hand, uvicorn + worker).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-THC-01–03 | 2.6/2.7 | BUILT | arrangement and contacts (2.6); agreed values used by the 2.7 timers | 2.6 DC tests; TH timer tests | |
| FR-THC-04 | 2.7 | BUILT | H/service.py confirm, may_confirm; H/jobs.py CONFIRM_HANDOFF; m handoff_widgets.dart | TH::test_fr_thc_04_* (3), test_ac_thc_01_* (2); W7 (3); LIVE7 | once per side; note when the quantity differs |
| FR-THC-05 | 2.7 | BUILT | donation_outcome; H/service.py record_outcome; 2.5 P4 hook | TH::test_fr_thc_05_*, AC-THC-01/03 tests | |
| FR-THC-06 | 2.7 | BUILT | H/service.py to_under_review, admin_*; H/jobs.py timers; dcc list under_review | TH::test_fr_thc_06_* (8), test_d_24_*, test_d_25_*, test_gr_06_*; W7 (5); LIVE7 | restricted party silent; frozen while Under Review |
| AC-THC-01 | 2.7 | BUILT | H/service.py confirm (T8, T11, P5) | TH::test_ac_thc_01_* (2); W7; LIVE7 | |
| AC-THC-02 | 2.7 | BUILT | H/jobs.py | TH::test_ac_thc_02_* | |
| AC-THC-03 | 2.7 | BUILT | H/service.py admin_cancel (T14 + P4 + I3 + TR6) | TH::test_ac_thc_03_*; W7; LIVE7 | |
| FR-NA-03.1 | 2.7 | BUILT | H/jobs.py collection reminders | TH::test_fr_na_03_1_*, test_ac_dcc_03_reminders_pause_* | 24 h / 2 h from settings |
| D-23 / D-24 / D-25 | 2.7 | BUILT | as above | TH::test_d_24_*, test_d_25_* | |

## Module 2.9 — DHT

Paths: `C/` = `backend/app/modules/dcc/` (history lives on the donation endpoints). Backend tests: **DH** = `b/tests/dht/test_dht.py`. **W9** = `m/test/dht_screens_test.dart`. **LIVE9** = `m/test_live/dht_api_live_test.dart` (by hand, uvicorn).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-DHT-01 | 2.9 | BUILT | donations = matches with confirmed_at; append-only logs/messages/confirmations/outcomes (0008–0010) | DH::test_fr_dht_01_* (2) | no delete endpoint |
| FR-DHT-02 | 2.9 | BUILT | C/service.py list_donations views | DH::test_fr_dht_01_02_*; W9; LIVE9 | |
| FR-DHT-03 | 2.9 | BUILT | C/service.py donation_out, _timeline (+ 2.7 page_fields); m dht/screens/timeline_screen.dart | DH::test_fr_dht_03_*; W9; LIVE9 | |
| FR-DHT-04 | 2.9 | BUILT | C/service.py HistoryFilters; C/router.py; m dht/screens/history_screen.dart | DH::test_fr_dht_04_* (2); W9 (2); LIVE9 | Amman calendar dates |
| FR-DHT-05 | 2.9 | BUILT | ownership in the query; administrators all + account_id | DH::test_fr_dht_05_* (2); W9 | messages per GR-16 (2.6) |

## Module 2.10 — ITR

Paths: `R/` = `backend/app/modules/itr/`. Backend tests: **IT** = `b/tests/itr/test_itr.py`. **W10** = `m/test/itr_screens_test.dart`. **LIVE10** = `m/test_live/itr_api_live_test.dart` (by hand, uvicorn + worker).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-ITR-01 | 2.10 | BUILT | R/compute.py completed_in, verified_totals | IT::test_fr_itr_01_* (3); LIVE10 | received, else offer quantity (D-42) |
| FR-ITR-02 | 2.10 | BUILT | R/compute.py organization; m itr/screens/impact_screens.dart | IT::test_fr_itr_01_02_06_*, test_fr_itr_02_*; W10 (2); LIVE10 | |
| FR-ITR-03 | 2.10 | BUILT | R/compute.py platform | IT::test_fr_itr_03_*; W10; LIVE10 | completion rate A-09 |
| FR-ITR-04 | 2.10 | BUILT | R/service.py reports, R/render.py, R/jobs.py; m ExportButtons + share_plus | IT::test_fr_itr_04_* (3); W10; LIVE10 | PDF (Arabic shaping) / CSV; snapshot D-33 |
| FR-ITR-05 | 2.10 | BUILT | impact_factor; R/compute.py estimates; R/service.py add_factor; m FactorsScreen | IT::test_fr_itr_05_* (5); W10 (2); LIVE10 | versioned by effective date |
| FR-ITR-06 | 2.10 | BUILT | only COMPLETED outcomes count | IT::test_fr_itr_01_02_06_* | |

## Module 2.13 — ORR

Paths: `O/` = `backend/app/modules/orr/`. Backend tests: **OT** = `b/tests/orr/test_orr.py`. **W13** = `m/test/orr_screens_test.dart`. **LIVE13** = `m/test_live/orr_api_live_test.dart` (by hand, uvicorn).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-ORR-01 | 2.13 | BUILT | O/service.py create_review, _check_values; m orr/screens/review_form_screen.dart | OT::test_fr_orr_01_02_*, test_fr_orr_01_freshness_only_for_food; W13 (2); LIVE13 | freshness food only; quantity prefill C3 |
| FR-ORR-02 | 2.13 | BUILT | O/service.py _check_values; review checks in 0012 | OT::test_fr_orr_01_02_*, test_fr_orr_02_* (8 cases); W13 | integers 1–5; comment ≤ 500 |
| FR-ORR-03 | 2.13 | BUILT | O/service.py (DONOR_FIELDS) | OT::test_fr_orr_03_*; W13; LIVE13 | |
| FR-ORR-04 | 2.13 | BUILT | review_party_uq, review_client_request_uq, trigger review_only_visibility | OT::test_fr_orr_04_* (2, incl. race); W13 (2); LIVE13 | no edit/delete endpoint |
| FR-ORR-05 | 2.13 | BUILT | O/service.py rating_summary; ovam/aidm stubs replaced | OT::test_fr_orr_05_* (2); W13 (2); LIVE13 | VISIBLE only, one decimal |
| FR-ORR-06 | 2.13 | BUILT | O/service.py organization_reviews; m OrganizationReviews | OT::test_fr_orr_06_*, test_c5_*; W13; LIVE13 | reviewer's current name |
| FR-ORR-07 | 2.13 | BUILT | O/service.py report_review; report_open_review_uq; m ReviewCard report | OT::test_fr_orr_07_* (2); W13; LIVE13 | Report type REVIEW (D-26) |
| FR-ORR-08 | 2.13 | BUILT | dcc _party_donation + access(DONATOR, RECEIVER) | OT::test_fr_orr_08_*; W13 | |
| FR-ORR-09 | 2.13 | BUILT | O/service.py moderate; review_moderation_log; m review_moderation_screens.dart | OT::test_fr_orr_09_* (4, incl. race), test_c9_*; W13 (2); LIVE13 | Keep / Remove (D-28); restore not built (C8) |

## Module 2.14 — ORA

Paths: `A/` = `backend/app/modules/ora/`. Backend tests: **AT** = `b/tests/ora/test_ora.py`. **W14** = `m/test/ora_screens_test.dart`. **LIVE14** = `m/test_live/ora_api_live_test.dart` (by hand, uvicorn).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-ORA-01 | 2.14 | BUILT | A/service.py ranking; m ora/widgets RankingCard | AT::test_fr_ora_01_*; W14 | estimated kg via 2.10 factors; litres excluded |
| FR-ORA-02 | 2.14 | BUILT | A/service.py top_contributors, period_range; m TopDonorsScreen | AT::test_fr_ora_02_*, test_c3_*; W14 (2); LIVE14 | MONTH/QUARTER/YEAR/CUSTOM, end capped at today |
| FR-ORA-03 | 2.14 | BUILT | placement (0013); A/service.py create_placement | AT::test_fr_ora_03_06_*; W14 | FEATURED needs a Donator (SD v2.2) |
| FR-ORA-04 | 2.14 | BUILT | A/service.py active_placements; aidm stub replaced; m HomePlacements, browse slot | AT::test_fr_ora_04_06_*; W14 (2); LIVE14 | every Approved account; Receiver browse |
| FR-ORA-05 | 2.14 | POSTPONED | — | — | badges are the §2.15 contribution tags (module 2.15) |
| FR-ORA-06 | 2.14 | BUILT | A/service.py create/update/remove, _check_cap under the settings lock | AT::test_fr_ora_06_* (3, incl. race), test_fr_ora_04_06_*; W14 (3); LIVE14 | cap per day; ends automatically (effective); hidden when restricted |
| FR-ORA-07 | 2.14 | BUILT | ranking never reads placements; m PlacementChip | AT::test_fr_ora_07_*; W14 | "Sponsored" label |
| FR-ORA-08 | 2.14 | BUILT | A/service.py ranking (score, ties) | AT::test_fr_ora_08_* (2) | D-29 weights from settings |
| FR-ORA-09 | 2.14 | BUILT | A/service.py suggestions; m PlacementsScreen suggestions + Feature | AT::test_fr_ora_09_*; W14; LIVE14 | last completed month |

## Module 2.15 — OQST

Paths: `Q/` = `backend/app/modules/oqst/`. Backend tests: **QT** = `b/tests/oqst/test_oqst.py`. **W15** = `m/test/oqst_screens_test.dart`. **LIVE15** = `m/test_live/oqst_api_live_test.dart` (by hand, uvicorn + `python -m app.modules.oqst.jobs`).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| Tag table (§2.15) | 2.15 | BUILT | migration 0014 (seeded `tag`), criteria in platform_settings | QT::test_fr_oqst_01_07_*; W15 | four tags, default criteria |
| FR-OQST-01 | 2.15 | BUILT | Q/service.py list_tags, tag_out | QT::test_fr_oqst_01_07_*; W15 | AR/EN name, description, icon, group, mode, criteria |
| FR-OQST-02 | 2.15 | BUILT | Q/service.py update_tag; m TagsScreen | QT::test_fr_oqst_02_*, test_fr_oqst_05_06_*; W15; LIVE15 | applied at the next reassessment; TAG_CHANGED |
| FR-OQST-03 | 2.15 | BUILT | Q/service.py shown_codes, decide; m TagRecommendationsScreen | QT::test_fr_oqst_03_* (4, incl. race); W15 (2); LIVE15 | Verified derived; recommendation queue |
| FR-OQST-04 | 2.15 | BUILT | Q/service.py tags_for; ovam/aidm stubs replaced; m TagBadges | QT::test_fr_oqst_03_04_*; W15 (2); LIVE15 | profiles, browse, proposals, rankings, admin account |
| FR-OQST-05 | 2.15 | BUILT | Q/jobs.py, Q/service.py run_reassessment, period_key | QT::test_fr_oqst_05_* (3, incl. race), test_top_contributor_*; LIVE15 | one run per period |
| FR-OQST-06 | 2.15 | BUILT | Q/service.py reassess_account, revoke, re_enable; m AccountTagsSection | QT::test_fr_oqst_06_* (2), test_fr_oqst_05_06_*, test_fr_oqst_03_premium_*; W15 | revoked stays revoked until re-enabled; TAG_ADDED / TAG_REMOVED |
| FR-OQST-07 | 2.15 | BUILT | QUALITY / CONTRIBUTION order; m TagBadges groups | QT::test_fr_oqst_01_07_*; W15 | separate groups |
| FR-ORA-05 | 2.15 | BUILT | TOP_CONTRIBUTOR = contribution badge from `ora.ranking` | QT::test_top_contributor_* | postponed from 2.14 |

## Module 2.16 — USVR

Paths: `V/` = `backend/app/modules/usvr/`. Backend tests: **VT** = `b/tests/usvr/test_usvr.py`. **W16** = `m/test/usvr_screens_test.dart`. **LIVE16** = `m/test_live/usvr_api_live_test.dart` (by hand, uvicorn).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-USVR-01 | 2.16 | BUILT | V/service.py create, _check; m OpportunityFormScreen | VT::test_fr_usvr_01_02_*; W16 (2); LIVE16 | |
| FR-USVR-02 | 2.16 | BUILT | required_skills, minimum_age | VT::test_fr_usvr_01_02_*; W16 | |
| FR-USVR-03 | 2.16 | BUILT (as stated) | provider = §2.1 institutional / independent accounts | VT (school, independent fixtures) | 03.2 REMOVED |
| FR-USVR-04 | 2.16 | BUILT | V/service.py browse; m BrowseOpportunitiesScreen | VT::test_fr_usvr_04_*; W16; LIVE16 | |
| FR-USVR-05 | 2.16 | REMOVED | — | — | D-04: no student accounts |
| FR-USVR-06 | 2.16 | BUILT | V/service.py apply; m ApplyScreen | VT::test_fr_usvr_06_* (2), test_ac_usvr_01_*; W16 (2); LIVE16 | declaration; one per provider |
| FR-USVR-07 | 2.16 | BUILT | V/service.py decide, withdraw; m OpportunityScreen | VT::test_ac_usvr_02_*, test_fr_usvr_07_* (3, incl. race); W16 (2); LIVE16 | over-capacity confirmation; contacts after acceptance |
| FR-USVR-08 | 2.16 | BUILT | §2.8 events through na.notify | VT (notification assertions in 01, 06, 07, 09); LIVE16 | |
| FR-USVR-09 | 2.16 | BUILT | V/service.py update, cancel | VT::test_fr_usvr_09_* (2); W16 | edit before the date; re-evaluated; changes notify |
| FR-USVR-10 | 2.16 | BUILT | V/service.py complete | VT::test_fr_usvr_10_*; W16 | Pending → CLOSED (SD v2.2) |
| FR-USVR-11 | 2.16 | BUILT | mine, applications/mine, admin list; m MyOpportunities/MyApplications | VT::test_fr_usvr_11_12_* | |
| FR-USVR-12 | 2.16 | BUILT | no participant data; _visible; counterpart_contact only when ACCEPTED | VT::test_fr_usvr_11_12_*, test_ac_usvr_02_* | |
| FR-USVR-13 | 2.16 | REMOVED | — | — | D-04: replaced by the declaration |
| AC-USVR-01 | 2.16 | BUILT | PARTICIPANTS_BELOW_MINIMUM | VT::test_ac_usvr_01_*; W16 | |
| AC-USVR-02 | 2.16 | BUILT | FILLED / back to OPEN | VT::test_ac_usvr_02_*; W16; LIVE16 | |

## Module 2.11 — AM

Paths: `M/` = `backend/app/modules/am/`. Backend tests: **MT** = `b/tests/am/test_am.py`. **W11** = `m/test/am_screens_test.dart`. **LIVE11** = `m/test_live/am_api_live_test.dart` (by hand, uvicorn).

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| FR-AM-01 | 2.11 | BUILT | M/service.py dashboard; ovam admin_accounts q/org_type/category; m AdminHomeScreen, OrgSearchScreen, AdminMenuButton | MT::test_fr_am_01_* (2); W11 (2); LIVE11 | the menu links every administrator screen |
| FR-AM-02 | 2.11 | BUILT | M/router.py reports (reads from 2.13); m ReportsScreen, ReportScreen | MT::test_fr_am_02_03_* (2); W11 (2); LIVE11 | DONATION + REVIEW |
| FR-AM-03 | 2.11 | BUILT | M/service.py add_note, investigate, resolve; report_note (0016) | MT::test_fr_am_02_03_* (2); W11; LIVE11 | REPORT_RESOLVED to the reporter and the other party |
| FR-AM-04 | 2.11 | BUILT | M/service.py action_log; m ActionLogScreen | MT::test_fr_am_04_*; W11; LIVE11 | the log itself since 2.1 |
| FR-AM-05 | 2.11 | BUILT | M/service.py monitoring; m MonitoringScreen | MT::test_fr_am_05_*; W11; LIVE11 | completion rate as 2.10 (A-09) |
| FR-AM-06 | 2.11 | BUILT | 2.1 account page reached from search | MT::test_fr_am_01_06_*; W11 | |
| Part I §6 settings | 2.11 | BUILT | M/service.py get/update_settings, settings_history; thc timer copy (C7); m AdminSettingsScreen | MT::test_part1_s6_* (2); W11; LIVE11 | version-checked, logged, applied to records created afterwards |

## Integration phase (P16)

Tests added by the integration phase. `E2E` = `b/tests/e2e/`.

| What | Requirement IDs | Test(s) |
|---|---|---|
| Flow a: register, administrator approves, log in | FR-OVAM-01/02/04, GR-01 | E2E/test_flows.py::test_e2e_a_register_approve_login |
| Flow b: offer, request, matching, both accept, confirmed | FR-DCM-01, FR-CNM-01, FR-AIDM-* | E2E/test_flows.py::test_e2e_b_* |
| Flow c: description, Drafts, confirm, matched | FR-AIDIE-*, NFR-AIQ-02 | E2E/test_flows.py::test_e2e_c_* |
| Flow d: chat, arrangement, handoff, history, impact, review | FR-DCC-*, FR-THC-*, FR-DHT-*, FR-ITR-*, FR-ORR-* | E2E/test_flows.py::test_e2e_d_* |
| Flow e: "did not happen", Under Review, administrator cancels, release and re-match | FR-THC-*, FR-AM-02/03, FR-AIDM-* | E2E/test_flows.py::test_e2e_e_* |
| Flow f: suspend an account with open proposals and a confirmed donation | AC-OVAM-37, FR-OVAM-05/06 | E2E/test_flows.py::test_e2e_f_* |
| Flow g: opportunity, applications, filled, completed | FR-USVR-* | E2E/test_flows.py::test_e2e_g_* |
| Flow h: AI unavailable: manual offer, fallback proposals, template explanations | NFR-REL-05 | E2E/test_flows.py::test_e2e_h_* |
| Every status change in every flow has its log row | GR-10, NFR-DATA-02 | E2E/conftest.py (`gr_10_logs_explain_every_status`, runs after each E2E test) |
| Check order on all 137 endpoints | GR-02, NFR-SEC-03 | E2E/test_cross_cutting_api.py::test_gr_02_* |
| Error format and spec-only error codes on all endpoints | GR-04 | E2E/test_cross_cutting_api.py::test_gr_04_* |
| Every notification event is raised, stored, and has Arabic and English text | FR-NA-*, FR-BIA-04 | E2E/test_cross_cutting_notifications.py |
| Demo data follows every rule | P16 STEP 5 | E2E/test_demo_seed.py |
| Every screen in Arabic, right to left, 360 dp, 200% text | FR-BIA-02, NFR-USAB-04/05, NFR-LOC-03 | m/test/integration_rtl_all_screens_test.dart |
| The app's API layer against the running backend, all modules | P16 STEP 3 | m/test_live/*_api_live_test.dart via scripts/live_checks.sh (15 checks) |

### IDs that had no row above

| Requirement ID | Module | Status | File(s) | Test(s) | Note |
|---|---|---|---|---|---|
| AC-OVAM-16 | 2.1 | BUILT | b/app/core/auth/service.py (lockout) | b/tests/ovam/test_register_login.py::test_ac_ovam_16_* (2) | same row as NFR-SEC-05 |
| AC-OVAM-37 | 2.1 | BUILT | b/app/modules/ovam/service.py (suspend) | b/tests/ovam/test_admin.py::test_ac_ovam_37_* (2); E2E flow f | |
| NFR-DATA-01 | all | BUILT | = GR-11: the only DELETE endpoints remove a Draft, a discarded extraction, an offer photo, the caller's own pending change request and a placement that has not started | test_gr_11_* (dcm, cnm); E2E GR-10 chain check | |
| NFR-DATA-03 | 0 | BUILT | = GR-10: log tables append-only by trigger | b/tests/core/test_core_misc.py::test_gr_10_log_tables_are_append_only | |
| NFR-LOC-01 | all | BUILT | UTF-8 JSON and database | Arabic text round-trips in every module's tests and in E2E/test_demo_seed.py | no test carries the ID in its name |
| NFR-LOC-02 | 0 | BUILT | = BR-BIA-01 | m/test/core_test.dart (BR-BIA-01 digits) | |
| NFR-LOC-03 | all | BUILT | direction from the app language | m/test/integration_rtl_all_screens_test.dart | |
| NFR-PRIV-01 | all | BUILT | only the fields §7 lists are stored | — | design rule, no single test |
| NFR-PRIV-02 | 2.16 | BUILT | applications store a participant count only | b/tests/usvr/* | brief 2.16 |
| NFR-PRIV-03 | — | REMOVED | — | — | removed by the Developer Requirements (coverage note) |
| NFR-USAB-02 | all | BUILT | one router, shared widgets (m/lib/core/widgets) | — | consistency is a design rule |
| NFR-USAB-05 | all | BUILT (part) | 200% text and semantic labels on every screen; primary colour on white is 6.5:1 | m/test/integration_rtl_all_screens_test.dart; m/test/auth_flow_test.dart (accessibility) | a TalkBack/VoiceOver pass on real phones is not done |
| FR-OVAM-07, FR-USVR-05, FR-USVR-13 | — | REMOVED | — | — | removed by the Developer Requirements (coverage note) |

### IDs with no automated proof (honest list)

These cannot be proven by the test suite. None of them blocks the demo.

| Requirement ID | What is missing | Why |
|---|---|---|
| NFR-PERF-01, NFR-PERF-02 | 3-second response for 95% of requests | no load test has been run; needs a hosted server |
| NFR-PERF-03, NFR-AIQ-01, NFR-AIQ-03 | AI speed and the 90% accuracy run | need an Anthropic API key (Q-25); sample sets and scripts are ready (`b/scripts/aidie_accuracy.py`, `aidm_accuracy.py`) |
| NFR-PERF-04 | matching within 1 minute under load | works within seconds in the live checks; not load-tested |
| NFR-REL-01, NFR-REL-02, NFR-REL-03 | 99% availability, daily backups, 4-hour recovery | hosting decisions; no server chosen yet |
| NFR-SCAL-01, NFR-SCAL-02 | 500 concurrent users, 100,000 donations | not measured; lists are paged and indexed |
| NFR-SEC-02 | HTTPS only | set at the hosting layer |
| NFR-USAB-01 | publish an offer in under 3 minutes without training | needs a test with real users |
| NFR-COMP-01, NFR-COMP-02 | Android 10+, iOS 16+ | set in the build files (minSdk 29, iOS 16.0); no iOS build has been made (Q-17) |
| REVIEW_RESTORED notification | never raised | no action restores a review (Q-28) |
| Phone push delivery | Firebase | needs the Firebase project files and an Apple account (Q-17); the in-app notification centre is tested |
