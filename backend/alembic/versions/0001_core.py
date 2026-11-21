"""core: settings (+ logs) seeded with Part I §6 defaults, admin_action_log, job, stored_file

Revision ID: 0001
Revises:
Create Date: 2026-11-21
"""

from __future__ import annotations

from decimal import Decimal

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

from app.core.migration_ops import create_forbid_function, drop_append_only, make_append_only

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None

TS = sa.DateTime(timezone=True)

# Part I §6 defaults (Developer Requirements v2.0). Values live in the database, never in code.
PLATFORM_DEFAULTS = {
    "id": 1,
    "version": 1,
    "login_lockout_failures": 5,  # fixed
    "login_lockout_minutes": 15,
    "session_idle_minutes": 30,  # fixed, NFR-SEC-04
    "password_reset_validity_minutes": 60,
    "collection_reminder_first_hours": 24,
    "collection_reminder_second_hours": 2,
    "second_confirmation_reminder_hours": 24,
    "under_review_limit_hours": 48,
    "no_confirmation_limit_hours": 48,
    "no_arrangement_limit_days": 7,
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
    "min_independent_participants": 5,  # fixed, D-04
}

MATCHING_DEFAULTS = {
    "id": 1,
    "version": 1,
    "weight_s": 30,
    "weight_q": 20,
    "weight_l": 20,
    "weight_a": 15,
    "weight_u": 15,
    "near_distance_km": 10,
    "max_distance_km": 50,
    "min_handoff_overlap_minutes": 30,
    "min_match_score": 50,
    "proposal_response_hours": 24,
}

LOG_TABLES = ("platform_setting_log", "matching_setting_log", "admin_action_log")


def _ck(table: str, name: str, sql: str) -> sa.CheckConstraint:
    return sa.CheckConstraint(sql, name=f"ck_{table}_{name}")


def _between(table: str, column: str, low: int, high: int) -> sa.CheckConstraint:
    return _ck(table, column, f"{column} BETWEEN {low} AND {high}")


def _int(name: str) -> sa.Column:
    return sa.Column(name, sa.Integer, nullable=False)


def _setting_log(table: str) -> None:
    op.create_table(
        table,
        sa.Column("id", sa.Uuid, primary_key=True),
        sa.Column("settings_version", sa.Integer, nullable=False),
        sa.Column("field_name", sa.String(60), nullable=False),
        sa.Column("old_value", pg.JSONB, nullable=True),
        sa.Column("new_value", pg.JSONB, nullable=True),
        sa.Column("actor_id", sa.Uuid, nullable=False),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name=f"pk_{table}"),
    )


def upgrade() -> None:
    create_forbid_function()

    t = "platform_settings"
    platform = op.create_table(
        t,
        sa.Column("id", sa.SmallInteger, nullable=False),
        _int("version"),
        sa.Column("updated_at", TS, nullable=False, server_default=sa.func.now()),
        _int("login_lockout_failures"),
        _int("login_lockout_minutes"),
        _int("session_idle_minutes"),
        _int("password_reset_validity_minutes"),
        _int("collection_reminder_first_hours"),
        _int("collection_reminder_second_hours"),
        _int("second_confirmation_reminder_hours"),
        _int("under_review_limit_hours"),
        _int("no_confirmation_limit_hours"),
        _int("no_arrangement_limit_days"),
        _int("under_review_highlight_days"),
        sa.Column("kg_per_meal", sa.Numeric(10, 3), nullable=False),
        _int("top_contributors_n"),
        _int("ranking_weight_completed"),
        _int("ranking_weight_kg"),
        _int("ranking_weight_consistency"),
        _int("ranking_weight_rating"),
        _int("max_active_placements"),
        sa.Column("tag_highly_rated_min_average", sa.Numeric(3, 2), nullable=False),
        _int("tag_highly_rated_min_reviews"),
        sa.Column("tag_premium_min_average", sa.Numeric(3, 2), nullable=False),
        _int("tag_premium_min_reviews"),
        _int("tag_premium_min_completed"),
        sa.Column("tag_reassessment_schedule", sa.String(10), nullable=False),
        _int("min_independent_participants"),
        sa.PrimaryKeyConstraint("id", name=f"pk_{t}"),
        _ck(t, "single_row", "id = 1"),
        _ck(t, "version", "version >= 1"),
        # Part I §6 allowed values
        _ck(t, "lockout_failures_fixed", "login_lockout_failures = 5"),
        _between(t, "login_lockout_minutes", 5, 60),
        _ck(t, "session_idle_fixed", "session_idle_minutes = 30"),
        _between(t, "password_reset_validity_minutes", 15, 1440),
        _between(t, "collection_reminder_first_hours", 1, 72),
        _between(t, "collection_reminder_second_hours", 1, 72),
        _between(t, "second_confirmation_reminder_hours", 1, 168),
        _between(t, "under_review_limit_hours", 1, 168),
        _ck(t, "under_review_after_reminder", "under_review_limit_hours > second_confirmation_reminder_hours"),
        _between(t, "no_confirmation_limit_hours", 24, 720),
        _between(t, "no_arrangement_limit_days", 1, 30),
        _between(t, "under_review_highlight_days", 1, 30),
        _ck(t, "kg_per_meal", "kg_per_meal > 0"),
        _between(t, "top_contributors_n", 1, 50),
        _ck(
            t,
            "ranking_weights",
            "ranking_weight_completed BETWEEN 0 AND 100 AND ranking_weight_kg BETWEEN 0 AND 100 "
            "AND ranking_weight_consistency BETWEEN 0 AND 100 AND ranking_weight_rating BETWEEN 0 AND 100 "
            "AND ranking_weight_completed + ranking_weight_kg + ranking_weight_consistency + ranking_weight_rating = 100",
        ),
        _between(t, "max_active_placements", 1, 20),
        _ck(t, "tag_averages", "tag_highly_rated_min_average BETWEEN 0 AND 5 AND tag_premium_min_average BETWEEN 0 AND 5"),
        _ck(
            t,
            "tag_counts",
            "tag_highly_rated_min_reviews >= 0 AND tag_premium_min_reviews >= 0 AND tag_premium_min_completed >= 0",
        ),
        _ck(t, "tag_schedule", "tag_reassessment_schedule IN ('DAILY','WEEKLY','MONTHLY')"),
        _ck(t, "min_participants_fixed", "min_independent_participants = 5"),
    )

    t = "matching_settings"
    matching = op.create_table(
        t,
        sa.Column("id", sa.SmallInteger, nullable=False),
        _int("version"),
        sa.Column("updated_at", TS, nullable=False, server_default=sa.func.now()),
        _int("weight_s"),
        _int("weight_q"),
        _int("weight_l"),
        _int("weight_a"),
        _int("weight_u"),
        _int("near_distance_km"),
        _int("max_distance_km"),
        _int("min_handoff_overlap_minutes"),
        _int("min_match_score"),
        _int("proposal_response_hours"),
        sa.PrimaryKeyConstraint("id", name=f"pk_{t}"),
        _ck(t, "single_row", "id = 1"),
        _ck(t, "version", "version >= 1"),
        _ck(
            t,
            "weights",
            "weight_s BETWEEN 0 AND 100 AND weight_q BETWEEN 0 AND 100 AND weight_l BETWEEN 0 AND 100 "
            "AND weight_a BETWEEN 0 AND 100 AND weight_u BETWEEN 0 AND 100 "
            "AND weight_s + weight_q + weight_l + weight_a + weight_u = 100",
        ),
        _between(t, "near_distance_km", 1, 100),
        _between(t, "max_distance_km", 2, 200),
        _ck(t, "distance_order", "near_distance_km < max_distance_km"),
        _between(t, "min_handoff_overlap_minutes", 5, 240),
        _between(t, "min_match_score", 1, 100),
        _between(t, "proposal_response_hours", 1, 168),
    )

    _setting_log("platform_setting_log")
    _setting_log("matching_setting_log")

    op.create_table(
        "admin_action_log",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("admin_id", sa.Uuid, nullable=False),
        sa.Column("action", sa.String(60), nullable=False),
        sa.Column("target_type", sa.String(40), nullable=False),
        sa.Column("target_id", sa.Uuid, nullable=True),
        sa.Column("reason", sa.String(500), nullable=True),
        sa.Column("details", pg.JSONB, nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_admin_action_log"),
    )
    op.create_index("ix_admin_action_log_created_at", "admin_action_log", ["created_at"])

    op.create_table(
        "job",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("kind", sa.String(60), nullable=False),
        sa.Column("payload", pg.JSONB, nullable=False, server_default=sa.text("'{}'::jsonb")),
        sa.Column("status", sa.String(10), nullable=False),
        sa.Column("attempts", sa.Integer, nullable=False, server_default="0"),
        sa.Column("run_after", TS, nullable=False),
        sa.Column("worker_lease_until", TS, nullable=True),
        sa.Column("last_error", sa.Text, nullable=True),
        sa.Column("finished_at", TS, nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_job"),
        _ck("job", "status", "status IN ('PENDING','RUNNING','DONE','FAILED')"),
    )
    op.create_index("ix_job_due", "job", ["status", "run_after"])

    op.create_table(
        "stored_file",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("owner_account_id", sa.Uuid, nullable=True),
        sa.Column("purpose", sa.String(40), nullable=False),
        sa.Column("content_type", sa.String(40), nullable=False),
        sa.Column("size_bytes", sa.Integer, nullable=False),
        sa.Column("sha256", sa.String(64), nullable=False),
        sa.Column("storage_key", sa.String(200), nullable=False),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_stored_file"),
        sa.UniqueConstraint("storage_key", name="uq_stored_file_storage_key"),
        _ck("stored_file", "content_type", "content_type IN ('application/pdf','image/jpeg','image/png')"),
        _ck("stored_file", "size", "size_bytes BETWEEN 1 AND 5242880"),
    )

    for table in LOG_TABLES:
        make_append_only(table)

    op.bulk_insert(platform, [PLATFORM_DEFAULTS])
    op.bulk_insert(matching, [MATCHING_DEFAULTS])


def downgrade() -> None:
    for table in LOG_TABLES:
        drop_append_only(table)
    for table in ("stored_file", "job", "admin_action_log", "matching_setting_log", "platform_setting_log", "matching_settings", "platform_settings"):
        op.drop_table(table)
    op.execute("DROP FUNCTION IF EXISTS forbid_update_delete();")
