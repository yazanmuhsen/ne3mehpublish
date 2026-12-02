"""Part I §6: every default seeded, ranges enforced by the database, read-only snapshot."""

from __future__ import annotations

import dataclasses
from decimal import Decimal

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from app.core.db import new_session
from app.core.settings import get_matching_settings, get_platform_settings

# Part I §6 defaults, written out from the spec (not imported from the migration).
PLATFORM_EXPECTED = {
    "login_lockout_failures": 5,
    "login_lockout_minutes": 15,
    "session_idle_minutes": 30,
    "password_reset_validity_minutes": 60,
    "collection_reminder_first_hours": 24,
    "collection_reminder_second_hours": 2,
    "second_confirmation_reminder_hours": 24,
    "under_review_limit_hours": 48,
    "no_confirmation_limit_hours": 48,
    "no_arrangement_limit_hours": 168,  # 2.11: 7 days kept in hours (brief C6)
    "under_review_highlight_days": 5,
    "kg_per_meal": Decimal("0.5"),
    "top_contributors_n": 10,
    "ranking_weight_completed": 30,
    "ranking_weight_kg": 30,
    "ranking_weight_consistency": 20,
    "ranking_weight_rating": 20,
    "max_active_placements": 5,
    "tag_highly_rated_min_average": Decimal("4.5"),
    "tag_highly_rated_min_reviews": 5,
    "tag_premium_min_average": Decimal("4.5"),
    "tag_premium_min_reviews": 10,
    "tag_premium_min_completed": 20,
    "tag_reassessment_schedule": "MONTHLY",
    "min_independent_participants": 5,
}
MATCHING_EXPECTED = {
    "weight_s": 30, "weight_q": 20, "weight_l": 20, "weight_a": 15, "weight_u": 15,
    "near_distance_km": 10, "max_distance_km": 50, "min_handoff_overlap_minutes": 30,
    "min_match_score": 50, "proposal_response_hours": 24,
}


def test_part1_s6_platform_settings_seeded_with_defaults():
    with new_session() as s:
        snap = get_platform_settings(s)
    assert {k: getattr(snap, k) for k in PLATFORM_EXPECTED} == PLATFORM_EXPECTED
    assert snap.version == 1


def test_part1_s6_matching_settings_seeded_with_defaults():
    with new_session() as s:
        snap = get_matching_settings(s)
    assert {k: getattr(snap, k) for k in MATCHING_EXPECTED} == MATCHING_EXPECTED


def test_part1_s6_every_setting_column_is_checked():
    """Nothing in the tables that this test does not know about (a new setting needs a test)."""
    with new_session() as s:
        p, m = get_platform_settings(s), get_matching_settings(s)
    meta = {"version", "updated_at"}
    assert {f.name for f in dataclasses.fields(p)} - meta == set(PLATFORM_EXPECTED)
    assert {f.name for f in dataclasses.fields(m)} - meta == set(MATCHING_EXPECTED)


def test_nfr_main_02_snapshot_is_read_only():
    with new_session() as s:
        snap = get_platform_settings(s)
    with pytest.raises(dataclasses.FrozenInstanceError):
        snap.session_idle_minutes = 5  # type: ignore[misc]


@pytest.mark.parametrize(
    "stmt",
    [
        "UPDATE platform_settings SET session_idle_minutes = 10",  # fixed
        "UPDATE platform_settings SET login_lockout_failures = 3",  # fixed
        "UPDATE platform_settings SET min_independent_participants = 4",  # fixed (D-04)
        "UPDATE platform_settings SET login_lockout_minutes = 61",
        "UPDATE platform_settings SET password_reset_validity_minutes = 14",
        "UPDATE platform_settings SET under_review_limit_hours = 24",  # must be > reminder (24)
        "UPDATE platform_settings SET kg_per_meal = 0",
        "UPDATE platform_settings SET ranking_weight_rating = 25",  # total != 100
        "UPDATE platform_settings SET max_active_placements = 21",
        "UPDATE platform_settings SET tag_reassessment_schedule = 'YEARLY'",
        "UPDATE matching_settings SET weight_s = 31",  # total != 100
        "UPDATE matching_settings SET near_distance_km = 50",  # near < max
        "UPDATE matching_settings SET max_distance_km = 201",
        "UPDATE matching_settings SET min_handoff_overlap_minutes = 4",
        "UPDATE matching_settings SET min_match_score = 0",
        "UPDATE matching_settings SET proposal_response_hours = 169",
        "UPDATE platform_settings SET id = 2",  # single row
        "UPDATE matching_settings SET id = 2",  # single row
    ],
)
def test_part1_s6_out_of_range_values_refused(stmt):
    with new_session() as s:
        with pytest.raises(DBAPIError):
            s.execute(text(stmt))
            s.commit()
        s.rollback()


def test_part1_s6_in_range_change_accepted_then_restored():
    with new_session() as s:
        s.execute(text("UPDATE matching_settings SET weight_s = 25, weight_q = 25"))
        assert get_matching_settings(s).weight_s == 25
        s.rollback()
        assert get_matching_settings(s).weight_s == 30
