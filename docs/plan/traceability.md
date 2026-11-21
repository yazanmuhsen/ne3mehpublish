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
