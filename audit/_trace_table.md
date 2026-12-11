| ID | Backend tests (by name) | App tests (files) | Result |
|---|---|---|---|
| AC-AIDIE-05 | 1: `test_ac_aidie_05_contacts_are_masked_dates_and_quantities_kept` | none | covered |
| AC-AIDIE-14 | 1: `test_ac_aidie_14_ambiguous_quantity_and_relative_expiry_stay_empty_with_hint_ambiguous` | `aidie_screens_test.dart` | covered |
| AC-AIDIE-18 | 1: `test_ac_aidie_18_third_draft_failing_leaves_no_draft_and_saved_failed` | none | covered |
| AC-AIDM-117 | 1: `test_ac_aidm_117_scores_50_00_proposed_and_49_98_not` | none | covered |
| AC-AIDM-118 | 1: `test_ac_aidm_118_exact_figures` | none | covered |
| AC-AIDM-119 | 2: `test_ac_aidm_119_failure_in_the_confirmation_rolls_everything_back`, `test_ac_aidm_119_simultaneous_final_acceptances_give_one_confirmed_match` | none | covered |
| AC-CNM-43 | 1: `test_ac_cnm_43_different_unit_counts_zero_and_the_request_stays_open` | `cnm_screens_test.dart` | covered |
| AC-CNM-46 | 1: `test_ac_cnm_46_eight_kg_six_then_five_counts_six_and_two_then_refuses_a_third` | `cnm_screens_test.dart` | covered |
| AC-CNM-49 | 1: `test_ac_cnm_49_release_on_a_closed_request_lowers_matched_and_keeps_closed` | `cnm_screens_test.dart` | covered |
| AC-DCC-01 | 2: `test_ac_dcc_01_after_completed_posting_is_refused_reading_stays`, `test_ac_dcc_01_posting_allowed_while_collected` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| AC-DCC-02 | 2: `test_ac_dcc_02_admin_reads_while_under_review`, `test_ac_dcc_02_admin_refused_until_a_report_then_posts_as_administrator` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| AC-DCC-03 | 2: `test_ac_dcc_03_changing_an_agreed_arrangement_goes_back_to_proposed_with_old_and_new_values`, `test_ac_dcc_03_reminders_pause_while_a_change_is_pending` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| AC-DCM-22 | 2: `test_ac_dcm_22_edit_cancels_both_open_proposals_and_notifies_after_commit`, `test_ac_dcm_22_failed_proposal_cancel_rolls_the_edit_back` | none | covered |
| AC-DCM-27 | 1: `test_ac_dcm_27_edit_and_final_acceptance_at_the_same_moment_one_wins` | none | covered |
| AC-DCM-40 | 2: `test_ac_dcm_40_an_offer_past_its_end_date_is_refused_for_edit`, `test_ac_dcm_40_expired_offer_is_not_matchable_before_the_job` | `dcm_screens_test.dart` | covered |
| AC-OVAM-16 | 2: `test_ac_ovam_16_five_failures_lock_for_15_minutes`, `test_ac_ovam_16_success_resets_the_count` | `ovam_screens_test.dart` | covered |
| AC-OVAM-37 | 2: `test_ac_ovam_37_failed_proposal_cancel_rolls_everything_back`, `test_ac_ovam_37_suspension_is_one_transaction` | `ovam_screens_test.dart` | covered |
| AC-OVAM-38 | 3: `test_ac_ovam_38_suspended_app_gets_suspended_then_login`, `test_ac_ovam_38_suspended_app_still_told_after_housekeeping_within_idle_limit`, `test_ac_ovam_38_suspended_next_request_refused_and_session_ended` | `auth_flow_test.dart` | covered |
| AC-THC-01 | 2: `test_ac_thc_01_handed_over_then_received_9_of_10_with_a_note_completes`, `test_ac_thc_01_if_the_charity_confirms_first_t8_and_t11_run_together` | `thc_screens_test.dart`, `thc_api_live_test.dart` | covered |
| AC-THC-02 | 1: `test_ac_thc_02_only_the_donor_confirms_reminder_at_24_h_under_review_at_48_h` | none | covered |
| AC-THC-03 | 1: `test_ac_thc_03_did_not_happen_then_admin_cancels_releases_quantity_and_reruns_matching` | `thc_screens_test.dart`, `thc_api_live_test.dart` | covered |
| AC-USVR-01 | 1: `test_ac_usvr_01_independent_needs_at_least_five_and_no_more_than_its_count` | `usvr_screens_test.dart` | covered |
| AC-USVR-02 | 1: `test_ac_usvr_02_twelve_and_eight_fill_twenty_and_a_withdrawal_reopens` | `usvr_screens_test.dart`, `usvr_api_live_test.dart` | covered |
| BR-AIDIE-03 | 1: `test_br_aidie_03_discard_only_failed_or_no_items` | `aidie_screens_test.dart` | covered |
| BR-AIDIE-04 | 2: `test_br_aidie_04_masking_rules`, `test_br_aidie_04_names_are_masked_before_the_ai` | none | covered |
| BR-AIDIE-06 | 2: `test_br_aidie_06_every_value_is_checked_and_nothing_is_guessed`, `test_br_aidie_06_quantity_that_is_not_a_number_stays_empty_later` | none | covered |
| BR-AIDM-30 | 6: `test_br_aidm_30_a_deferred_pair_whose_offer_ended_is_closed_ineligible`, `test_br_aidm_30_a_failed_call_raises_ai_down`, `test_br_aidm_30_a_missing_or_malformed_pair_answer_is_invalid_not_down` … | none | covered |
| BR-BIA-01 | none | `backend_test.dart`, `auth_flow_test.dart`, `core_test.dart` … | covered |
| BR-DCM-09 | 5: `test_br_dcm_09_other_moves_refused`, `test_br_dcm_09_t10_t12_t13_t14_review_paths`, `test_br_dcm_09_t2_t3_t4_drafts` … | none | covered |
| BR-OVAM-02 | 1: `test_br_ovam_02_only_the_listed_transitions` | none | covered |
| BR-OVAM-04 | 1: `test_br_ovam_04_lengths_trimmed_and_eastern_digits` | `core_test.dart` | covered |
| FR-AIDIE-01 | 2: `test_fr_aidie_01_accepted_at_once_as_processing_and_stored_verbatim`, `test_fr_aidie_01_description_required_and_too_long` | `aidie_screens_test.dart`, `aidie_api_live_test.dart` | covered |
| FR-AIDIE-02 | 4: `test_fr_aidie_02_at_most_ten_drafts_and_more_items_found`, `test_fr_aidie_02_demo_text_reaches_the_ai_unchanged_apart_from_masking`, `test_fr_aidie_02_no_valid_item_is_no_items_found` … | `aidie_screens_test.dart` | covered |
| FR-AIDIE-03 | 3: `test_fr_aidie_03_04_draft_with_description_and_hints`, `test_fr_aidie_03_confirm_applies_the_2_2_rules_and_keeps_the_id`, `test_fr_aidie_03_confirm_errors_leave_the_draft_unchanged` | `aidie_screens_test.dart` | covered |
| FR-AIDIE-04 | none | `aidie_screens_test.dart` | covered |
| FR-AIDIE-05 | 1: `test_fr_aidie_05_description_goes_with_the_last_draft_only_when_no_offer_exists` | `aidie_screens_test.dart` | covered |
| FR-AIDIE-06 | 8: `test_fr_aidie_06_a_late_answer_for_an_older_attempt_is_ignored`, `test_fr_aidie_06_anything_outside_the_agreed_structure_is_ai_response_invalid`, `test_fr_aidie_06_provider_errors_map_to_failure_codes` … | `aidie_screens_test.dart` | covered |
| FR-AIDM-01 | 9: `test_fr_aidm_01_a_proposal_reserves_nothing_and_changes_no_status`, `test_fr_aidm_01_a_run_proposes_a_qualifying_pair_with_every_input_stored`, `test_fr_aidm_01_an_unexpected_error_requeues_then_fails_after_5` … | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| FR-AIDM-02 | 4: `test_fr_aidm_02_hard_rules_category_distance_overlap_handling`, `test_fr_aidm_02_haversine_two_decimals_and_approximate_km`, `test_fr_aidm_02_no_hard_rule_on_units_different_unit_scores_q_zero` … | `aidm_screens_test.dart` | covered |
| FR-AIDM-03 | 9: `test_fr_aidm_03_a_stale_pair_is_discarded_and_re_run`, `test_fr_aidm_03_a_valid_ai_explanation_is_stored_in_both_languages`, `test_fr_aidm_03_an_invalid_explanation_falls_back_to_the_template` … | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| FR-AIDM-04 | 2: `test_fr_aidm_04_nothing_below_the_minimum_is_stored_and_never_reaches_the_ai`, `test_fr_aidm_04_one_grouped_match_proposed_per_account_per_run` | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| FR-AIDM-05 | 5: `test_fr_aidm_05_p1_suspension_cancels_open_proposals_counterparty_unavailable`, `test_fr_aidm_05_p2_offer_edit_cancels_open_proposals_and_tells_the_charity`, `test_fr_aidm_05_p3_request_close_cancels_open_proposals_and_tells_the_donor` … | `aidm_screens_test.dart` | covered |
| FR-AIDM-06 | 8: `test_fr_aidm_06_a_party_that_accepted_cannot_reject_the_other_can`, `test_fr_aidm_06_an_expired_pair_is_blocked_a_window_cancelled_one_is_not`, `test_fr_aidm_06_counterparty_unavailable_offer_unavailable_request_unavailable` … | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| FR-AIDM-07 | 6: `test_fr_aidm_07_a_fully_covered_request_cancels_its_other_proposals`, `test_fr_aidm_07_a_partly_covered_request_keeps_its_other_proposals`, `test_fr_aidm_07_both_parties_accepting_at_the_same_moment_confirms_once` … | `aidm_screens_test.dart` | covered |
| FR-AM-01 | 2: `test_fr_am_01_06_organization_search_by_name_any_case_with_type_category_and_status`, `test_fr_am_01_the_home_shows_live_counts_under_review_with_age_and_the_last_actions` | `am_screens_test.dart` | covered |
| FR-AM-02 | 3: `test_fr_am_02_03_a_review_report_opens_the_review_and_resolving_notifies_reporter_and_author`, `test_fr_am_02_03_donation_report_notes_investigate_resolve_and_both_sides_notified`, `test_fr_am_02_04_05_administrator_endpoints_refuse_organizations` | `am_screens_test.dart` | covered |
| FR-AM-03 | none | none | SEE NOTE |
| FR-AM-04 | 2: `test_fr_am_04_admin_action_written_in_same_transaction`, `test_fr_am_04_the_action_log_lists_every_administrator_write_with_filters` | `am_screens_test.dart` | covered |
| FR-AM-05 | 1: `test_fr_am_05_monitoring_for_a_period` | `am_screens_test.dart` | covered |
| FR-AM-06 | named in `am/test_am.py` | none | covered |
| FR-BIA-01 | none | none | SEE NOTE |
| FR-BIA-02 | none | `aidie_screens_test.dart`, `aidm_screens_test.dart`, `am_screens_test.dart` … | covered |
| FR-BIA-03 | 4: `test_fr_bia_03_admin_may_save_language`, `test_fr_bia_03_language_saved_to_account_and_applied_at_login`, `test_fr_bia_03_pending_account_may_change_language` … | `live_mode_test.dart`, `auth_flow_test.dart` | covered |
| FR-BIA-04 | 2: `test_fr_bia_04_language_of_the_recipient_at_send_time`, `test_fr_bia_04_push_text_both_languages` | `na_screens_test.dart` | covered |
| FR-CNM-01 | 2: `test_fr_cnm_01_only_approved_receivers_create`, `test_fr_cnm_01_receiver_creates_an_open_request_logged_and_matching_queued` | `cnm_screens_test.dart` | covered |
| FR-CNM-02 | 2: `test_fr_cnm_02_field_codes`, `test_fr_cnm_02_item_name_optional_and_blank_is_null` | `cnm_screens_test.dart` | covered |
| FR-CNM-03 | 2: `test_fr_cnm_03_window_rules_part_i_5`, `test_fr_cnm_03_windows_none_after_needed_by_but_open_until_does_not_limit_them` | `cnm_screens_test.dart` | covered |
| FR-CNM-04 | 10: `test_fr_cnm_04_closed_never_reopens_and_expired_cannot_close`, `test_fr_cnm_04_edit_bumps_version_records_old_new_runs_p3_and_tr5`, `test_fr_cnm_04_edit_only_while_effectively_open` … | `cnm_screens_test.dart` | covered |
| FR-CNM-05 | 8: `test_fr_cnm_05_a_match_id_belongs_to_one_request`, `test_fr_cnm_05_completion_on_an_open_request_changes_no_status`, `test_fr_cnm_05_i2_is_idempotent_per_match` … | `cnm_screens_test.dart` | covered |
| FR-CNM-06 | 2: `test_fr_cnm_06_dates_not_before_today`, `test_fr_cnm_06_high_urgency_needs_needed_by_and_open_until_on_or_before_it` | `cnm_screens_test.dart`, `cnm_api_live_test.dart` | covered |
| FR-DCC-01 | 3: `test_fr_dcc_01_both_parties_post_the_other_side_is_notified_messages_oldest_first`, `test_fr_dcc_01_list_active_donations_newest_first`, `test_fr_dcc_01_plain_text_1_to_1000` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| FR-DCC-02 | 5: `test_fr_dcc_02_field_checks`, `test_fr_dcc_02_first_proposal_needs_no_version_later_ones_do`, `test_fr_dcc_02_not_in_the_past_and_food_not_after_expiry_and_free_of_windows` … | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| FR-DCC-03 | 3: `test_fr_dcc_03_accept_requires_the_acceptors_handoff_contact`, `test_fr_dcc_03_contact_checks_and_log`, `test_fr_dcc_03_page_shows_locations_prefill_and_both_contacts_prefilled_from_profiles` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| FR-DCC-04 | 1: `test_fr_dcc_04_changes_only_while_the_offer_is_matched` | `dcc_screens_test.dart` | covered |
| FR-DCC-05 | 1: `test_fr_dcc_05_messages_cannot_be_edited_or_deleted` | none | covered |
| FR-DCC-06 | 2: `test_fr_dcc_06_description_10_to_1000_and_known_types`, `test_fr_dcc_06_report_creates_a_donation_report_once_status_unchanged` | `dcc_screens_test.dart`, `dcc_api_live_test.dart` | covered |
| FR-DCM-01 | 2: `test_fr_dcm_01_4_repeat_client_request_id_returns_the_same_offer`, `test_fr_dcm_01_created_available_with_log_and_matching_request` | `dcm_screens_test.dart` | covered |
| FR-DCM-02 | 7: `test_fr_dcm_02_2_quantity_zero_negative_too_big_or_not_numeric`, `test_fr_dcm_02_4_food_needs_expiry_not_in_the_past`, `test_fr_dcm_02_5_availability_dates` … | `dcm_screens_test.dart` | covered |
| FR-DCM-03 | 2: `test_fr_dcm_03_pickup_location`, `test_fr_dcm_03_windows_count_and_dates` | none | covered |
| FR-DCM-04 | 8: `test_fr_dcm_04_11_stale_version_offer_changed`, `test_fr_dcm_04_cancel_available_runs_p2_with_reason`, `test_fr_dcm_04_cancel_matched_runs_p4_and_tells_the_charity` … | `dcm_screens_test.dart` | covered |
| FR-DCM-05 | 1: `test_fr_dcm_05_validate_offer_for_publish_is_exposed` | none | covered |
| FR-DCM-06 | 2: `test_fr_dcm_06_expiry_runs_hourly_in_amman`, `test_fr_dcm_06_job_records_expiry_cancels_proposals_and_notifies` | `dcm_screens_test.dart` | covered |
| FR-DCM-07 | 3: `test_fr_dcm_07_add_and_remove_photos_logged_without_version_change`, `test_fr_dcm_07_at_most_five_photos`, `test_fr_dcm_07_photos_only_while_available_and_only_by_the_owner` | `dcm_screens_test.dart` | covered |
| FR-DHT-01 | 2: `test_fr_dht_01_02_views_active_completed_cancelled_proposals_are_not_donations`, `test_fr_dht_01_donation_records_are_never_deleted` | none | covered |
| FR-DHT-02 | none | `dht_screens_test.dart` | covered |
| FR-DHT-03 | 1: `test_fr_dht_03_detail_quantities_names_and_a_merged_timeline` | `dht_screens_test.dart`, `dht_api_live_test.dart` | covered |
| FR-DHT-04 | 2: `test_fr_dht_04_date_bounds_use_the_amman_calendar_day`, `test_fr_dht_04_filters_combine_category_and_confirmation_dates` | `dht_screens_test.dart` | covered |
| FR-DHT-05 | 2: `test_fr_dht_05_own_donations_only_administrators_see_all_and_filter_by_account`, `test_fr_dht_05_volunteer_providers_are_refused` | `dht_screens_test.dart` | covered |
| FR-ITR-01 | 3: `test_fr_itr_01_02_06_totals_only_from_completed_with_the_received_quantity`, `test_fr_itr_01_admin_completed_without_a_receipt_uses_the_offer_quantity`, `test_fr_itr_01_different_units_are_never_summed` | none | covered |
| FR-ITR-02 | 1: `test_fr_itr_02_period_validation` | `itr_screens_test.dart` | covered |
| FR-ITR-03 | 1: `test_fr_itr_03_overview_accounts_offers_requests_and_completion_rate` | `itr_screens_test.dart` | covered |
| FR-ITR-04 | 3: `test_fr_itr_04_a_failing_report_is_retried_then_failed`, `test_fr_itr_04_a_pdf_report_in_arabic_stores_its_figures_and_reopens_unchanged`, `test_fr_itr_04_csv_report_utf8_with_bom_and_platform_scope_for_administrators` | `itr_screens_test.dart` | covered |
| FR-ITR-05 | 5: `test_fr_itr_05_factor_management_is_admin_only_validated_versioned_and_audited`, `test_fr_itr_05_meals_from_the_seeded_kg_per_meal_with_formula_and_factor`, `test_fr_itr_05_pieces_and_boxes_need_an_average_weight_litres_never_converted` … | `itr_screens_test.dart` | covered |
| FR-ITR-06 | none | none | SEE NOTE |
| FR-NA-01 | 2: `test_fr_na_01_notify_writes_one_row_per_recipient`, `test_gr_15_fr_na_01_fr_na_06_channels_per_event` | `na_screens_test.dart` | covered |
| FR-NA-02 | 5: `test_fr_na_02_account_emails_reach_suspended_and_deactivated_accounts`, `test_fr_na_02_nothing_for_suspended_or_deactivated_recipients`, `test_fr_na_02_suspended_after_the_notice_was_written_is_skipped` … | `na_screens_test.dart` | covered |
| FR-NA-03 | 2: `test_fr_na_03_1_collection_reminders_24_h_and_2_h_before_once_each`, `test_fr_na_03_ed_12_reminder_written_once_per_key` | none | covered |
| FR-NA-04 | 2: `test_fr_na_04_1_change_notification_keeps_previous_and_new_values`, `test_fr_na_04_1_change_request_approved_carries_previous_and_new` | `na_screens_test.dart` | covered |
| FR-NA-05 | 5: `test_fr_na_05_list_newest_first_with_unread_count`, `test_fr_na_05_mark_all_read_only_the_callers`, `test_fr_na_05_mark_read_recipient_only_and_idempotent` … | `na_screens_test.dart` | covered |
| FR-NA-06 | 1: `test_gr_15_fr_na_01_fr_na_06_channels_per_event` | none | covered |
| FR-OQST-01 | 1: `test_fr_oqst_01_07_the_four_tags_with_names_icons_groups_modes_and_criteria` | `oqst_screens_test.dart` | covered |
| FR-OQST-02 | 1: `test_fr_oqst_02_administrators_edit_criteria_and_mode_with_the_version` | none | covered |
| FR-OQST-03 | 4: `test_fr_oqst_03_04_verified_is_derived_for_every_approved_account_on_profiles_browse_proposals_and_admin`, `test_fr_oqst_03_a_recommendation_no_longer_applying_is_superseded`, `test_fr_oqst_03_premium_is_recommended_and_assigned_only_when_an_administrator_approves` … | `oqst_screens_test.dart` | covered |
| FR-OQST-04 | none | `oqst_screens_test.dart` | covered |
| FR-OQST-05 | 3: `test_fr_oqst_05_06_automatic_tags_are_added_and_removed_at_reassessment_once_per_period`, `test_fr_oqst_05_schedule_period_keys`, `test_fr_oqst_05_two_workers_at_the_same_moment_one_run` | none | covered |
| FR-OQST-06 | 2: `test_fr_oqst_06_a_revoked_tag_is_not_reassigned_until_re_enabled`, `test_fr_oqst_06_verified_can_be_revoked_and_comes_back_at_once_when_re_enabled` | `oqst_screens_test.dart` | covered |
| FR-OQST-07 | none | none | SEE NOTE |
| FR-ORA-01 | 1: `test_fr_ora_01_figures_per_donator_totals_estimated_kg_litres_excluded_distinct_charities` | `ora_screens_test.dart` | covered |
| FR-ORA-02 | 1: `test_fr_ora_02_top_n_for_each_period_visible_to_approved_accounts_and_administrators` | `ora_screens_test.dart` | covered |
| FR-ORA-03 | 1: `test_fr_ora_03_06_create_rules_and_admin_log` | `ora_screens_test.dart` | covered |
| FR-ORA-05 | none | none | SEE NOTE |
| FR-ORA-07 | 1: `test_fr_ora_07_sponsored_placements_never_affect_the_ranking` | `ora_screens_test.dart` | covered |
| FR-ORA-08 | 2: `test_fr_ora_08_score_is_the_weighted_sum_of_the_four_criteria`, `test_fr_ora_08_ties_more_completed_then_earlier_registration` | `ora_screens_test.dart` | covered |
| FR-ORR-01 | 2: `test_fr_orr_01_02_charity_reviews_donor_with_freshness_for_food_and_quantity_matched`, `test_fr_orr_01_freshness_only_for_food` | `orr_screens_test.dart`, `orr_api_live_test.dart` | covered |
| FR-ORR-03 | 1: `test_fr_orr_03_donor_reviews_charity_communication_coordination_punctuality_overall` | `orr_screens_test.dart`, `orr_api_live_test.dart` | covered |
| FR-ORR-04 | 2: `test_fr_orr_04_one_review_per_party_repeat_returns_it_never_edited_or_deleted`, `test_fr_orr_04_two_reviews_by_the_same_party_at_the_same_moment_store_one` | `orr_screens_test.dart`, `orr_api_live_test.dart` | covered |
| FR-ORR-05 | 2: `test_fr_orr_05_average_of_visible_overall_ratings_one_decimal_with_count`, `test_fr_orr_05_browse_and_proposal_cards_carry_the_rating` | `orr_screens_test.dart`, `orr_api_live_test.dart` | covered |
| FR-ORR-06 | 1: `test_fr_orr_06_newest_first_with_date_ratings_comment_and_the_reviewer_current_name` | none | covered |
| FR-ORR-07 | 2: `test_fr_orr_07_any_approved_account_that_sees_a_review_may_report_it`, `test_fr_orr_07_reason_required_at_most_500_and_only_approved_organizations` | `orr_screens_test.dart`, `orr_api_live_test.dart` | covered |
| FR-ORR-08 | 1: `test_fr_orr_08_only_the_two_accounts_and_only_after_completion` | none | covered |
| FR-ORR-09 | 4: `test_fr_orr_09_a_reason_is_required_and_only_administrators_moderate`, `test_fr_orr_09_keep_leaves_the_review_visible_and_resolves_its_reports`, `test_fr_orr_09_remove_hides_the_review_leaves_the_average_and_notifies_reviewer_and_reporters` … | `orr_screens_test.dart` | covered |
| FR-OVAM-01 | named in `core/test_auth.py`, `ovam/test_admin.py`, `ovam/test_register_login.py` | none | covered |
| FR-OVAM-02 | named in `ovam/test_admin.py`, `ovam/test_profile.py` | none | covered |
| FR-OVAM-03 | none | none | SEE NOTE |
| FR-OVAM-04 | 5: `test_fr_ovam_04_admin_login_routes_as_admin`, `test_fr_ovam_04_login_returns_token_and_account`, `test_fr_ovam_04_logout_ends_only_this_session` … | `core_test.dart` | covered |
| FR-OVAM-05 | none | none | SEE NOTE |
| FR-OVAM-06 | none | none | SEE NOTE |
| FR-OVAM-07 | none | none | SEE NOTE |
| FR-THC-01 | none | none | SEE NOTE |
| FR-THC-02 | none | none | SEE NOTE |
| FR-THC-03 | none | none | SEE NOTE |
| FR-THC-04 | 3: `test_fr_thc_04_confirmations_only_after_an_agreed_arrangement`, `test_fr_thc_04_each_side_has_its_own_answers`, `test_fr_thc_04_received_quantity_rules` | `thc_screens_test.dart` | covered |
| FR-THC-05 | 1: `test_fr_thc_05_donor_cancelling_a_matched_offer_records_outcome_cancelled` | none | covered |
| FR-THC-06 | 8: `test_fr_thc_06_a_restricted_party_counts_as_silent`, `test_fr_thc_06_admin_marks_completed_t13_plus_p5`, `test_fr_thc_06_admin_under_review_list_with_age_and_highlight_after_5_days` … | `thc_screens_test.dart` | covered |
| FR-USVR-01 | 1: `test_fr_usvr_01_02_a_charity_publishes_an_open_opportunity_and_providers_are_notified` | `usvr_screens_test.dart` | covered |
| FR-USVR-02 | none | none | SEE NOTE |
| FR-USVR-03 | none | none | SEE NOTE |
| FR-USVR-04 | 1: `test_fr_usvr_04_providers_browse_open_future_opportunities_soonest_first_with_search_dates_and_distance` | `usvr_screens_test.dart` | covered |
| FR-USVR-05 | none | none | SEE NOTE |
| FR-USVR-06 | 2: `test_fr_usvr_06_application_rules`, `test_fr_usvr_06_no_application_for_filled_cancelled_or_started` | none | covered |
| FR-USVR-07 | 3: `test_fr_usvr_07_over_capacity_needs_confirmation_reject_with_reason_and_decisions_only_once`, `test_fr_usvr_07_two_acceptances_at_the_same_moment_cannot_both_overfill`, `test_fr_usvr_07_withdraw_until_the_start_and_on_the_date_a_filled_stays_filled` | `usvr_screens_test.dart`, `usvr_api_live_test.dart` | covered |
| FR-USVR-08 | none | none | SEE NOTE |
| FR-USVR-09 | 2: `test_fr_usvr_09_cancel_with_a_reason_cancels_and_notifies_all_applications`, `test_fr_usvr_09_edit_before_the_date_with_version_needed_not_below_accepted_and_changes_notify` | none | covered |
| FR-USVR-10 | 1: `test_fr_usvr_10_after_the_end_attendance_for_every_accepted_application_then_completed` | `usvr_screens_test.dart` | covered |
| FR-USVR-11 | 1: `test_fr_usvr_11_12_each_side_sees_only_its_own_and_administrators_see_all` | none | covered |
| FR-USVR-12 | none | none | SEE NOTE |
| FR-USVR-13 | none | none | SEE NOTE |
| GR-01 | 7: `test_gr_01_approved_account_passes`, `test_gr_01_deactivated_refused_at_login`, `test_gr_01_pending_account_not_approved` … | `backend_test.dart`, `auth_flow_test.dart`, `core_test.dart` | covered |
| GR-02 | 26: `test_gr_02_administrators_cannot_arrange_or_report`, `test_gr_02_authenticate_missing_token_unauthenticated`, `test_gr_02_authenticate_unknown_token_unauthenticated` … | `aidie_api_live_test.dart`, `cnm_api_live_test.dart`, `dcm_api_live_test.dart` … | covered |
| GR-03 | 3: `test_gr_03_a_suspended_donor_cannot_edit`, `test_gr_03_deactivated_next_request_refused`, `test_gr_03_status_read_at_query_time` | none | covered |
| GR-04 | 14: `test_gr_02_step_5_an_unknown_record_is_not_found_never_forbidden_and_gr_04_on_every_error`, `test_gr_04_database_down_is_service_unavailable`, `test_gr_04_error_body_shape` … | `backend_test.dart`, `core_test.dart` | covered |
| GR-05 | 5: `test_gr_05_amman_date_differs_from_utc_date_near_midnight`, `test_gr_05_local_amman_time_to_utc`, `test_gr_05_naive_datetimes_refused` … | none | covered |
| GR-06 | 5: `test_gr_06_both_confirmations_at_the_same_moment_complete_once`, `test_gr_06_lock_order_sorts_mixed_targets`, `test_gr_06_lock_order_violation_detected` … | none | covered |
| GR-07 | 11: `test_gr_07_after_commit_runs_only_after_success`, `test_gr_07_expired_lease_is_reclaimed`, `test_gr_07_failing_after_commit_never_undoes_the_change` … | none | covered |
| GR-08 | 10: `test_gr_08_a_repeated_message_returns_the_stored_one`, `test_gr_08_conditional_update_exactly_one_of_two_concurrent_actions_wins`, `test_gr_08_language_noop_changes_nothing` … | `aidie_screens_test.dart`, `cnm_screens_test.dart`, `dcm_screens_test.dart` … | covered |
| GR-09 | named in `cnm/test_expiry_visibility.py`, `dcm/test_read_photos_expiry.py`, `e2e/conftest.py` | `dcm_screens_test.dart`, `ora_screens_test.dart` | covered |
| GR-10 | 4: `test_gr_10_log_tables_are_append_only`, `test_gr_10_offer_logs_are_append_only`, `test_gr_10_request_logs_are_append_only` … | none | covered |
| GR-11 | 2: `test_gr_11_edited_windows_keep_ids_and_removed_rows`, `test_gr_11_replaced_windows_are_kept_as_history` | none | covered |
| GR-12 | 8: `test_gr_12_documents_pdf_jpg_png`, `test_gr_12_exactly_5_mb_accepted`, `test_gr_12_failed_transaction_leaves_no_file_and_no_row` … | none | covered |
| GR-13 | 1: `test_gr_13_twenty_per_page` | `backend_test.dart` | covered |
| GR-14 | 2: `test_gr_14_close_reason_at_most_500`, `test_gr_14_reason_trimmed_and_limited` | `na_screens_test.dart` | covered |
| GR-15 | 6: `test_gr_15_account_email_only_for_account_events_and_reset`, `test_gr_15_account_email_sent_in_the_recipients_language`, `test_gr_15_fr_na_01_fr_na_06_channels_per_event` … | none | covered |
| GR-16 | named in `dcc/test_dcc.py`, `dht/test_dht.py`, `e2e/test_flows.py` | none | covered |
| NFR-AIQ-01 | none | none | SEE NOTE |
| NFR-AIQ-02 | 1: `test_nfr_aiq_02_drafts_are_not_listed_shown_or_matchable` | none | covered |
| NFR-AIQ-03 | none | none | SEE NOTE |
| NFR-COMP-01 | none | none | SEE NOTE |
| NFR-COMP-02 | none | none | SEE NOTE |
| NFR-DATA-01 | none | none | SEE NOTE |
| NFR-DATA-02 | none | none | SEE NOTE |
| NFR-DATA-03 | none | none | SEE NOTE |
| NFR-LOC-01 | none | none | SEE NOTE |
| NFR-LOC-02 | none | none | SEE NOTE |
| NFR-LOC-03 | none | none | SEE NOTE |
| NFR-MAIN-01 | none | none | SEE NOTE |
| NFR-MAIN-02 | 1: `test_nfr_main_02_snapshot_is_read_only` | none | covered |
| NFR-MAIN-03 | none | none | SEE NOTE |
| NFR-PERF-01 | none | none | SEE NOTE |
| NFR-PERF-02 | none | none | SEE NOTE |
| NFR-PERF-03 | named in `aidie/test_worker.py` | none | covered |
| NFR-PERF-04 | none | none | SEE NOTE |
| NFR-PERF-05 | 1: `test_nfr_perf_05_delivered_on_the_first_poll_after_commit` | none | covered |
| NFR-PRIV-01 | none | none | SEE NOTE |
| NFR-PRIV-02 | none | none | SEE NOTE |
| NFR-PRIV-03 | none | none | SEE NOTE |
| NFR-PRIV-04 | 1: `test_nfr_priv_04_only_instruction_codes_and_masked_text_are_sent` | none | covered |
| NFR-REL-01 | none | none | SEE NOTE |
| NFR-REL-02 | none | none | SEE NOTE |
| NFR-REL-03 | none | none | SEE NOTE |
| NFR-REL-04 | named in `core/test_core_misc.py` | none | covered |
| NFR-REL-05 | 6: `test_nfr_rel_05_empty_same_type_batch_makes_no_call_and_instruction_defaults_empty`, `test_nfr_rel_05_stub_explain_template`, `test_nfr_rel_05_stub_extract_ai_unavailable` … | `aidm_api_live_test.dart` | covered |
| NFR-SCAL-01 | none | none | SEE NOTE |
| NFR-SCAL-02 | none | none | SEE NOTE |
| NFR-SEC-01 | none | none | SEE NOTE |
| NFR-SEC-02 | none | none | SEE NOTE |
| NFR-SEC-03 | none | none | SEE NOTE |
| NFR-SEC-04 | 3: `test_nfr_sec_04_activity_slides_the_idle_window`, `test_nfr_sec_04_idle_30_minutes_exactly_still_valid`, `test_nfr_sec_04_idle_over_30_minutes_expires` | none | covered |
| NFR-SEC-05 | none | none | SEE NOTE |
| NFR-SEC-06 | named in `core/test_files.py` | none | covered |
| NFR-SEC-07 | 2: `test_nfr_sec_07_reset_link_not_kept_after_sending`, `test_nfr_sec_07_token_stored_only_as_sha256` | none | covered |
| NFR-USAB-01 | none | none | SEE NOTE |
| NFR-USAB-02 | none | none | SEE NOTE |
| NFR-USAB-03 | none | none | SEE NOTE |
| NFR-USAB-04 | none | `demo_screens_test.dart`, `demo_shells_test.dart`, `auth_flow_test.dart` … | covered |
| NFR-USAB-05 | none | none | SEE NOTE |
| PFR-AIDIE-01 | 8: `test_pfr_aidie_01_a_lost_lease_is_reclaimed_until_the_stuck_limit`, `test_pfr_aidie_01_a_restricted_owner_is_not_notified`, `test_pfr_aidie_01_drafts_never_expire` … | `aidie_screens_test.dart`, `aidie_api_live_test.dart` | covered |
| PFR-AIDM-01 | 1: `test_pfr_aidm_01_detail_public_fields_score_explanation_distance_no_address` | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| PFR-AIDM-02 | 1: `test_pfr_aidm_02_inbox_filters_and_needs_my_response_soonest_closing_first` | `aidm_screens_test.dart` | covered |
| PFR-AIDM-03 | 2: `test_pfr_aidm_03_browse_newest_first_category_distance_and_my_proposal`, `test_pfr_aidm_03_others_are_refused_and_unavailable_offers_hidden` | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| PFR-AIDM-04 | 5: `test_pfr_aidm_04_a_change_is_versioned_logged_per_field_and_audited`, `test_pfr_aidm_04_a_new_minimum_affects_only_new_proposals`, `test_pfr_aidm_04_a_run_uses_the_settings_read_at_its_start` … | `aidm_screens_test.dart`, `aidm_api_live_test.dart` | covered |
| PFR-AIDM-05 | 1: `test_pfr_aidm_05_admin_list_filters_and_detail_with_ai_reason_and_addresses` | `aidm_screens_test.dart` | covered |
| PFR-CNM-01 | 2: `test_pfr_cnm_01_detail_owner_and_admin_others_not_found`, `test_pfr_cnm_01_own_list_newest_first_with_effective_filter` | `cnm_screens_test.dart` | covered |
| PFR-CNM-02 | 2: `test_pfr_cnm_02_requests_carry_no_contact_details`, `test_pfr_cnm_02_visibility` | none | covered |
| PFR-CNM-03 | 6: `test_pfr_cnm_03_expiry_runs_hourly_in_amman`, `test_pfr_cnm_03_i2_refused_on_an_effectively_expired_request`, `test_pfr_cnm_03_job_records_t8_runs_p3_and_notifies` … | none | covered |
| PFR-DCM-01 | 3: `test_pfr_dcm_01_detail_owner_and_admin_others_not_found`, `test_pfr_dcm_01_history_with_actor_names`, `test_pfr_dcm_01_own_list_newest_first_no_drafts_effective_filter` | `dcm_screens_test.dart` | covered |
| PFR-DCM-02 | 2: `test_pfr_dcm_02_photo_file_for_receivers_of_visible_offers_only`, `test_pfr_dcm_02_public_view_rules` | none | covered |
| PFR-NA-01 | 8: `test_pfr_na_01_all_tokens_invalid_ends_as_no_device`, `test_pfr_na_01_device_token_validation`, `test_pfr_na_01_every_device_of_the_account` … | `na_screens_test.dart` | covered |
| PFR-OVAM-01 | 2: `test_pfr_ovam_01_3_email_case_insensitive`, `test_pfr_ovam_01_3_email_unique_and_stored_lowercase` | none | covered |
