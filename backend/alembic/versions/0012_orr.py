"""orr (2.13): review, review_moderation_log; report gets its REVIEW shape

Revision ID: 0012
Revises: 0011
Create Date: 2026-11-30

FR-ORR-04: one review per party per donation (review_party_uq), never edited or deleted — a trigger lets only
`visibility` / `updated_at` change (moderation, FR-ORR-09). review_moderation_log is append-only (GR-10).
D-26: reviews are reported through the 2.6 `report` table: review_id FK, the REVIEW shape, a 1–500 reason,
and one unresolved report per reporter per review (report_open_review_uq).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only

revision = '0012'
down_revision = '0011'
branch_labels = None
depends_on = None

_RATINGS = ('overall_rating', 'quality_rating', 'condition_rating', 'freshness_rating', 'communication_rating', 'coordination_rating',
            'punctuality_rating')

REVIEW_GUARD_FN = """
CREATE OR REPLACE FUNCTION review_only_visibility() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'table review: DELETE is not allowed' USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF (to_jsonb(NEW) - 'visibility' - 'updated_at') IS DISTINCT FROM (to_jsonb(OLD) - 'visibility' - 'updated_at') THEN
        RAISE EXCEPTION 'table review: only visibility may change' USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END
$$;
"""


def upgrade() -> None:
    op.create_table('review',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('reviewer_id', sa.Uuid(), nullable=False),
    sa.Column('reviewee_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('direction', sa.String(length=30), nullable=False),
    sa.Column('overall_rating', sa.SmallInteger(), nullable=False),
    sa.Column('quality_rating', sa.SmallInteger(), nullable=True),
    sa.Column('condition_rating', sa.SmallInteger(), nullable=True),
    sa.Column('freshness_rating', sa.SmallInteger(), nullable=True),
    sa.Column('quantity_matched', sa.Boolean(), nullable=True),
    sa.Column('communication_rating', sa.SmallInteger(), nullable=True),
    sa.Column('coordination_rating', sa.SmallInteger(), nullable=True),
    sa.Column('punctuality_rating', sa.SmallInteger(), nullable=True),
    sa.Column('comment', sa.String(length=500), nullable=True),
    sa.Column('visibility', sa.String(length=10), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("direction IN ('RECEIVER_REVIEWS_DONOR','DONOR_REVIEWS_RECEIVER')", name=op.f('ck_review_direction')),
    sa.CheckConstraint("visibility IN ('VISIBLE','REMOVED')", name=op.f('ck_review_visibility')),
    *(sa.CheckConstraint(f'{c} IS NULL OR {c} BETWEEN 1 AND 5', name=op.f(f'ck_review_{c}_range')) for c in _RATINGS),
    sa.CheckConstraint(
        "direction <> 'RECEIVER_REVIEWS_DONOR' OR (quality_rating IS NOT NULL AND condition_rating IS NOT NULL "
        "AND quantity_matched IS NOT NULL AND communication_rating IS NULL AND coordination_rating IS NULL AND punctuality_rating IS NULL)",
        name=op.f('ck_review_receiver_shape')),
    sa.CheckConstraint(
        "direction <> 'DONOR_REVIEWS_RECEIVER' OR (communication_rating IS NOT NULL AND coordination_rating IS NOT NULL "
        "AND punctuality_rating IS NOT NULL AND quality_rating IS NULL AND condition_rating IS NULL AND freshness_rating IS NULL "
        "AND quantity_matched IS NULL)",
        name=op.f('ck_review_donor_shape')),
    sa.CheckConstraint('comment IS NULL OR char_length(comment) BETWEEN 1 AND 500', name=op.f('ck_review_comment_length')),
    sa.CheckConstraint('reviewer_id <> reviewee_id', name=op.f('ck_review_not_self')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_review_match_id_donation_match'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['reviewer_id'], ['account.id'], name=op.f('fk_review_reviewer_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['reviewee_id'], ['account.id'], name=op.f('fk_review_reviewee_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_review'))
    )
    op.create_index('review_party_uq', 'review', ['match_id', 'reviewer_id'], unique=True)
    op.create_index('review_client_request_uq', 'review', ['reviewer_id', 'client_request_id'], unique=True)
    op.create_index('ix_review_reviewee_created', 'review', ['reviewee_id', 'created_at'], unique=False)
    op.execute(REVIEW_GUARD_FN)
    op.execute("CREATE TRIGGER review_only_visibility BEFORE UPDATE OR DELETE ON review FOR EACH ROW EXECUTE FUNCTION review_only_visibility();")
    op.execute("CREATE TRIGGER review_no_truncate BEFORE TRUNCATE ON review FOR EACH STATEMENT EXECUTE FUNCTION forbid_update_delete();")

    op.create_table('review_moderation_log',
    sa.Column('review_id', sa.Uuid(), nullable=False),
    sa.Column('action', sa.String(length=10), nullable=False),
    sa.Column('from_visibility', sa.String(length=10), nullable=False),
    sa.Column('to_visibility', sa.String(length=10), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=False),
    sa.Column('admin_id', sa.Uuid(), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("action IN ('KEEP','REMOVE')", name=op.f('ck_review_moderation_log_action')),
    sa.CheckConstraint('char_length(reason) BETWEEN 1 AND 500', name=op.f('ck_review_moderation_log_reason_length')),
    sa.ForeignKeyConstraint(['admin_id'], ['account.id'], name=op.f('fk_review_moderation_log_admin_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['review_id'], ['review.id'], name=op.f('fk_review_moderation_log_review_id_review'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_review_moderation_log'))
    )
    op.create_index(op.f('ix_review_moderation_log_review_id'), 'review_moderation_log', ['review_id'], unique=False)
    make_append_only('review_moderation_log')

    op.create_foreign_key(op.f('fk_report_review_id_review'), 'report', 'review', ['review_id'], ['id'], ondelete='RESTRICT')
    op.execute("ALTER TABLE report DROP CONSTRAINT ck_report_description_length")
    op.execute("ALTER TABLE report ADD CONSTRAINT ck_report_description_length CHECK ("
               "(type = 'DONATION' AND char_length(description) BETWEEN 10 AND 1000) "
               "OR (type = 'REVIEW' AND char_length(description) BETWEEN 1 AND 500))")
    op.execute("ALTER TABLE report ADD CONSTRAINT ck_report_review_shape CHECK ("
               "type <> 'REVIEW' OR (review_id IS NOT NULL AND match_id IS NULL AND problem_type IS NULL))")
    op.create_index('report_open_review_uq', 'report', ['review_id', 'reporter_id'], unique=True,
                    postgresql_where=sa.text("type = 'REVIEW' AND status <> 'RESOLVED'"))


def downgrade() -> None:
    op.drop_index('report_open_review_uq', table_name='report', postgresql_where=sa.text("type = 'REVIEW' AND status <> 'RESOLVED'"))
    op.execute("ALTER TABLE report DROP CONSTRAINT ck_report_review_shape")
    op.execute("ALTER TABLE report DROP CONSTRAINT ck_report_description_length")
    op.execute("ALTER TABLE report ADD CONSTRAINT ck_report_description_length CHECK (char_length(description) BETWEEN 10 AND 1000)")
    op.drop_constraint(op.f('fk_report_review_id_review'), 'report', type_='foreignkey')
    drop_append_only('review_moderation_log')
    op.drop_index(op.f('ix_review_moderation_log_review_id'), table_name='review_moderation_log')
    op.drop_table('review_moderation_log')
    op.execute("DROP TRIGGER IF EXISTS review_only_visibility ON review;")
    op.execute("DROP TRIGGER IF EXISTS review_no_truncate ON review;")
    op.execute("DROP FUNCTION IF EXISTS review_only_visibility();")
    op.drop_index('ix_review_reviewee_created', table_name='review')
    op.drop_index('review_client_request_uq', table_name='review')
    op.drop_index('review_party_uq', table_name='review')
    op.drop_table('review')
