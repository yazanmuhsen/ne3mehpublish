"""ovam (2.1): full account fields, statuses/categories/languages per the module, change requests,
reset tokens, rate-limit counters

Revision ID: 0003
Revises: 0002
Create Date: 2026-11-22

Organization accounts created before 2.1 (development seed only) lack the fields 2.1 requires
(address, contact, phone, registration number + document, pin). Inventing values would be worse
than stopping, so the upgrade refuses when such rows exist; reset the development database instead.
Administrator rows are converted in place.
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None

TS = sa.DateTime(timezone=True)

ORG_COMPLETE = (
    "role <> 'ORG' OR status = 'REJECTED' OR ("
    "address_text IS NOT NULL AND contact_person_name IS NOT NULL AND phone IS NOT NULL "
    "AND (category = 'INDEPENDENT_VOLUNTEER' OR (registration_number IS NOT NULL AND document_file_id IS NOT NULL)) "
    "AND (category NOT IN ('BUSINESS','CHARITY') OR latitude IS NOT NULL) "
    "AND (category <> 'INDEPENDENT_VOLUNTEER' OR participant_count IS NOT NULL))"
)

RESET_HINT = (
    "Organization accounts from before module 2.1 exist (development seed). Reset the development "
    "database, then re-seed:  docker compose down -v && docker compose up -d db && "
    "cd backend && uv run alembic upgrade head && uv run python -m app.seed"
)


def upgrade() -> None:
    conn = op.get_bind()
    if conn.execute(sa.text("SELECT count(*) FROM account WHERE role = 'ORG'")).scalar():
        raise RuntimeError(RESET_HINT)

    # ---- account: language and enumerations per module 2.1 --------------------------------------
    for ck in ("ck_account_status", "ck_account_language", "ck_account_admin_shape", "ck_account_category_type"):
        op.drop_constraint(ck, "account", type_="check")
    op.alter_column("account", "language", new_column_name="preferred_language")
    op.execute("UPDATE account SET preferred_language = upper(preferred_language)")

    op.add_column("account", sa.Column("registration_number", sa.String(50), nullable=True))
    op.add_column("account", sa.Column("description", sa.String(500), nullable=True))
    op.add_column("account", sa.Column("address_text", sa.String(200), nullable=True))
    op.add_column("account", sa.Column("latitude", sa.Float, nullable=True))
    op.add_column("account", sa.Column("longitude", sa.Float, nullable=True))
    op.add_column("account", sa.Column("contact_person_name", sa.String(100), nullable=True))
    op.add_column("account", sa.Column("phone", sa.String(16), nullable=True))
    op.add_column("account", sa.Column("logo_file_id", sa.Uuid, nullable=True))
    op.add_column("account", sa.Column("document_file_id", sa.Uuid, nullable=True))
    op.add_column("account", sa.Column("participant_count", sa.Integer, nullable=True))
    op.add_column("account", sa.Column("failed_login_count", sa.Integer, nullable=False, server_default="0"))
    op.add_column("account", sa.Column("locked_until", TS, nullable=True))
    op.alter_column("account", "failed_login_count", server_default=None)
    op.create_foreign_key("fk_account_logo_file_id_stored_file", "account", "stored_file", ["logo_file_id"], ["id"], ondelete="RESTRICT")
    op.create_foreign_key("fk_account_document_file_id_stored_file", "account", "stored_file", ["document_file_id"], ["id"], ondelete="RESTRICT")
    op.create_index("ix_account_status", "account", ["status"])

    op.create_check_constraint("ck_account_status", "account", "status IN ('PENDING','APPROVED','REJECTED','SUSPENDED','DEACTIVATED')")
    op.create_check_constraint("ck_account_language", "account", "preferred_language IN ('AR','EN')")
    op.create_check_constraint(
        "ck_account_admin_shape",
        "account",
        "role <> 'ADMIN' OR (category IS NULL AND org_type IS NULL AND kind IS NULL AND status = 'APPROVED' "
        "AND registration_number IS NULL AND address_text IS NULL AND latitude IS NULL AND contact_person_name IS NULL "
        "AND phone IS NULL AND logo_file_id IS NULL AND document_file_id IS NULL AND participant_count IS NULL)",
    )
    op.create_check_constraint(
        "ck_account_category_type",
        "account",
        "role <> 'ORG' OR ("
        "(category = 'BUSINESS' AND org_type = 'DONATOR' AND kind IS NULL) OR "
        "(category = 'CHARITY' AND org_type = 'RECEIVER' AND kind IS NULL) OR "
        "(category IN ('SCHOOL','UNIVERSITY') AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INSTITUTIONAL') OR "
        "(category = 'INDEPENDENT_VOLUNTEER' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INDEPENDENT'))",
    )
    op.create_check_constraint("ck_account_org_complete", "account", ORG_COMPLETE)
    op.create_check_constraint("ck_account_location_pair", "account", "(latitude IS NULL) = (longitude IS NULL)")
    op.create_check_constraint(
        "ck_account_location_range", "account", "latitude IS NULL OR (latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180)"
    )
    op.create_check_constraint(
        "ck_account_participants", "account", "participant_count IS NULL OR (participant_count >= 1 AND category = 'INDEPENDENT_VOLUNTEER')"
    )
    op.create_check_constraint("ck_account_failed_login_count", "account", "failed_login_count >= 0")

    # ---- status log: the module's event list -------------------------------------------------------
    op.create_check_constraint(
        "ck_account_status_log_event",
        "account_status_log",
        "event IN ('REGISTERED','APPROVED','REJECTED','RESUBMITTED','SUSPENDED','DEACTIVATED','REACTIVATED')",
    )

    # ---- change requests ------------------------------------------------------------------------------
    op.create_table(
        "profile_change_request",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("account_id", sa.Uuid, nullable=False),
        sa.Column("current_name", sa.String(100), nullable=False),
        sa.Column("current_registration_number", sa.String(50), nullable=True),
        sa.Column("requested_name", sa.String(100), nullable=True),
        sa.Column("requested_registration_number", sa.String(50), nullable=True),
        sa.Column("document_file_id", sa.Uuid, nullable=True),
        sa.Column("status", sa.String(10), nullable=False),
        sa.Column("reason", sa.String(500), nullable=True),
        sa.Column("decided_at", TS, nullable=True),
        sa.Column("decided_by_type", sa.String(20), nullable=True),
        sa.Column("decided_by_id", sa.Uuid, nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_profile_change_request"),
        sa.ForeignKeyConstraint(["account_id"], ["account.id"], ondelete="RESTRICT", name="fk_profile_change_request_account_id_account"),
        sa.ForeignKeyConstraint(["document_file_id"], ["stored_file.id"], ondelete="RESTRICT",
                                name="fk_profile_change_request_document_file_id_stored_file"),
        sa.ForeignKeyConstraint(["decided_by_id"], ["account.id"], ondelete="RESTRICT", name="fk_profile_change_request_decided_by_id_account"),
        sa.CheckConstraint("status IN ('PENDING','APPROVED','REJECTED','CANCELLED')", name="ck_profile_change_request_status"),
        sa.CheckConstraint("requested_name IS NOT NULL OR requested_registration_number IS NOT NULL",
                           name="ck_profile_change_request_something_requested"),
        sa.CheckConstraint("requested_registration_number IS NULL OR document_file_id IS NOT NULL",
                           name="ck_profile_change_request_document_with_number"),
        sa.CheckConstraint("status <> 'REJECTED' OR reason IS NOT NULL", name="ck_profile_change_request_reject_reason"),
        sa.CheckConstraint("(status = 'PENDING') = (decided_at IS NULL) AND (status = 'PENDING') = (decided_by_type IS NULL)",
                           name="ck_profile_change_request_decided"),
        sa.CheckConstraint("decided_by_type IS NULL OR decided_by_type IN ('ADMIN','ORGANIZATION','SYSTEM')",
                           name="ck_profile_change_request_decided_by_type"),
        sa.CheckConstraint("decided_by_type IS NULL OR (decided_by_type = 'SYSTEM') = (decided_by_id IS NULL)",
                           name="ck_profile_change_request_decided_by"),
    )
    op.create_index("pcr_one_pending_uq", "profile_change_request", ["account_id"], unique=True,
                    postgresql_where=sa.text("status = 'PENDING'"))
    op.create_index("ix_profile_change_request_status", "profile_change_request", ["status"])

    # ---- reset tokens ------------------------------------------------------------------------------------
    op.create_table(
        "password_reset_token",
        sa.Column("id", sa.Uuid, nullable=False),
        sa.Column("account_id", sa.Uuid, nullable=False),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("expires_at", TS, nullable=False),
        sa.Column("used_at", TS, nullable=True),
        sa.Column("invalidated_at", TS, nullable=True),
        sa.Column("created_at", TS, nullable=False),
        sa.PrimaryKeyConstraint("id", name="pk_password_reset_token"),
        sa.UniqueConstraint("token_hash", name="uq_password_reset_token_token_hash"),
        sa.ForeignKeyConstraint(["account_id"], ["account.id"], ondelete="RESTRICT", name="fk_password_reset_token_account_id_account"),
    )
    op.create_index("ix_password_reset_token_account_id", "password_reset_token", ["account_id"])

    # ---- rate limit (SD ED-13) -------------------------------------------------------------------------
    op.create_table(
        "rate_limit_counter",
        sa.Column("key", sa.String(300), nullable=False),
        sa.Column("window_start", TS, nullable=False),
        sa.Column("count", sa.Integer, nullable=False),
        sa.PrimaryKeyConstraint("key", "window_start", name="pk_rate_limit_counter"),
    )


def downgrade() -> None:
    conn = op.get_bind()
    if conn.execute(sa.text("SELECT count(*) FROM account WHERE role = 'ORG'")).scalar():
        raise RuntimeError("Organization accounts exist; downgrading below 2.1 would lose their data.")
    op.drop_table("rate_limit_counter")
    op.drop_index("ix_password_reset_token_account_id", table_name="password_reset_token")
    op.drop_table("password_reset_token")
    op.drop_index("ix_profile_change_request_status", table_name="profile_change_request")
    op.drop_index("pcr_one_pending_uq", table_name="profile_change_request")
    op.drop_table("profile_change_request")
    op.drop_constraint("ck_account_status_log_event", "account_status_log", type_="check")
    for ck in ("ck_account_failed_login_count", "ck_account_participants", "ck_account_location_range", "ck_account_location_pair",
               "ck_account_org_complete", "ck_account_category_type", "ck_account_admin_shape", "ck_account_language", "ck_account_status"):
        op.drop_constraint(ck, "account", type_="check")
    op.drop_index("ix_account_status", table_name="account")
    op.drop_constraint("fk_account_document_file_id_stored_file", "account", type_="foreignkey")
    op.drop_constraint("fk_account_logo_file_id_stored_file", "account", type_="foreignkey")
    for col in ("locked_until", "failed_login_count", "participant_count", "document_file_id", "logo_file_id", "phone",
                "contact_person_name", "longitude", "latitude", "address_text", "description", "registration_number"):
        op.drop_column("account", col)
    op.execute("UPDATE account SET preferred_language = lower(preferred_language)")
    op.alter_column("account", "preferred_language", new_column_name="language")
    op.create_check_constraint("ck_account_status", "account",
                               "status IN ('PENDING_APPROVAL','APPROVED','REJECTED','SUSPENDED','DEACTIVATED')")
    op.create_check_constraint("ck_account_language", "account", "language IN ('ar','en')")
    op.create_check_constraint(
        "ck_account_admin_shape", "account",
        "role <> 'ADMIN' OR (category IS NULL AND org_type IS NULL AND kind IS NULL AND status = 'APPROVED')",
    )
    op.create_check_constraint(
        "ck_account_category_type", "account",
        "role <> 'ORG' OR ("
        "(category = 'BUSINESS' AND org_type = 'DONATOR' AND kind IS NULL) OR "
        "(category = 'CHARITY' AND org_type = 'RECEIVER' AND kind IS NULL) OR "
        "(category = 'SCHOOL_UNIVERSITY' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INSTITUTIONAL') OR "
        "(category = 'INDEPENDENT_VOLUNTEER' AND org_type = 'VOLUNTEER_PROVIDER' AND kind = 'INDEPENDENT'))",
    )
