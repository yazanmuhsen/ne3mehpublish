"""accounts and auth: account, account_status_log, auth_session; FKs to account from core tables

Revision ID: 0002
Revises: 0001
Create Date: 2026-11-21
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None

TS = sa.DateTime(timezone=True)

# Columns in core tables that point at an account (added now that the table exists).
ACCOUNT_FKS = (
    ("admin_action_log", "admin_id"),
    ("stored_file", "owner_account_id"),
    ("platform_setting_log", "actor_id"),
    ("matching_setting_log", "actor_id"),
)


def upgrade() -> None:
    op.create_table(
        "account",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("email", sa.String(254), nullable=False),
        sa.Column("password_hash", sa.String(200), nullable=False),
        sa.Column("role", sa.String(10), nullable=False),
        sa.Column("status", sa.String(20), nullable=False),
        sa.Column("category", sa.String(30), nullable=True),
        sa.Column("org_type", sa.String(30), nullable=True),
        sa.Column("kind", sa.String(20), nullable=True),
        sa.Column("name", sa.String(100), nullable=False),
        sa.Column("language", sa.String(2), nullable=False),
        sa.Column("version", sa.Integer, nullable=False),
        sa.Column("created_at", TS, nullable=False),
        sa.Column("updated_at", TS, nullable=False),
        sa.Column("last_login_at", TS, nullable=True),
        sa.PrimaryKeyConstraint("id", name="pk_account"),
        sa.UniqueConstraint("email", name="uq_account_email"),
        sa.CheckConstraint("email = lower(email)", name="ck_account_email_lowercase"),
        sa.CheckConstraint("role IN ('ORG','ADMIN')", name="ck_account_role"),
        sa.CheckConstraint(
            "status IN ('PENDING_APPROVAL','APPROVED','REJECTED','SUSPENDED','DEACTIVATED')", name="ck_account_status"
        ),
        sa.CheckConstraint("language IN ('ar','en')", name="ck_account_language"),
        sa.CheckConstraint(
            "role <> 'ADMIN' OR (category IS NULL AND org_type IS NULL AND kind IS NULL AND status = 'APPROVED')",
            name="ck_account_admin_shape",
        ),
        sa.CheckConstraint(
            "role <> 'ORG' OR ("
            "(category = 'BUSINESS' AND org_type = 'DONATOR' AND kind IS NULL) OR "
            "(category = 'CHARITY' AND org_type = 'RECEIVER' AND kind IS NULL) OR "
            "(category = 'SCHOOL_UNIVERSITY' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INSTITUTIONAL') OR "
            "(category = 'INDEPENDENT_VOLUNTEER' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INDEPENDENT'))",
            name="ck_account_category_type",
        ),
        sa.CheckConstraint("char_length(name) BETWEEN 2 AND 100", name="ck_account_name_length"),
    )

    op.create_table(
        "account_status_log",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("account_id", sa.Uuid, nullable=False),
        sa.Column("from_status", sa.String(40), nullable=True),
        sa.Column("to_status", sa.String(40), nullable=False),
        sa.Column("event", sa.String(60), nullable=False),
        sa.Column("reason", sa.String(500), nullable=True),
        sa.Column("actor_type", sa.String(20), nullable=False),
        sa.Column("actor_id", sa.Uuid, nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_account_status_log"),
        sa.ForeignKeyConstraint(
            ["account_id"], ["account.id"], ondelete="RESTRICT", name="fk_account_status_log_account_id_account"
        ),
        sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name="ck_account_status_log_actor_type"),
        sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name="ck_account_status_log_actor"),
    )
    op.create_index("ix_account_status_log_account_id", "account_status_log", ["account_id"])
    make_append_only("account_status_log")

    op.create_table(
        "auth_session",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("account_id", sa.Uuid, nullable=False),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("last_seen_at", TS, nullable=False),
        sa.Column("ended_at", TS, nullable=True),
        sa.Column("end_reason", sa.String(30), nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_auth_session"),
        sa.UniqueConstraint("token_hash", name="uq_auth_session_token_hash"),
        sa.ForeignKeyConstraint(["account_id"], ["account.id"], ondelete="RESTRICT", name="fk_auth_session_account_id_account"),
        sa.CheckConstraint(
            "end_reason IS NULL OR end_reason IN ('LOGOUT','IDLE','ACCOUNT_SUSPENDED','ACCOUNT_DEACTIVATED')",
            name="ck_auth_session_end_reason",
        ),
        sa.CheckConstraint("(ended_at IS NULL) = (end_reason IS NULL)", name="ck_auth_session_ended"),
    )
    op.create_index(
        "ix_auth_session_account_open", "auth_session", ["account_id"], postgresql_where=sa.text("ended_at IS NULL")
    )

    for table, column in ACCOUNT_FKS:
        op.create_foreign_key(f"fk_{table}_{column}_account", table, "account", [column], ["id"], ondelete="RESTRICT")


def downgrade() -> None:
    for table, column in ACCOUNT_FKS:
        op.drop_constraint(f"fk_{table}_{column}_account", table, type_="foreignkey")
    op.drop_table("auth_session")
    drop_append_only("account_status_log")
    op.drop_table("account_status_log")
    op.drop_table("account")
