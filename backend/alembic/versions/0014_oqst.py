"""oqst (2.15): tag (seeded), tag_assignment, tag_revocation, tag_recommendation, tag_reassessment_run

Revision ID: 0014
Revises: 0013
Create Date: 2026-12-01

DR §2.15 tag table and D-30: Verified is derived (never assigned), the others are interval rows; revocations block
automatic assignment until re-enabled; recommendations wait for an administrator; one reassessment run per period.
Criteria values stay in platform_settings (brief C1).
"""

from __future__ import annotations

from datetime import UTC, datetime

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = '0014'
down_revision = '0013'
branch_labels = None
depends_on = None

TAGS = [
    ("VERIFIED", "QUALITY", ["DONATOR", "RECEIVER", "VOLUNTEER_PROVIDER"], "Verified", "موثّقة",
     "The organization's registration was checked and approved by Ne3meh.", "تحققت نِعمة من تسجيل المنظمة واعتمدته.", "verified", "DERIVED"),
    ("HIGHLY_RATED", "QUALITY", ["DONATOR", "RECEIVER"], "Highly Rated", "تقييم مرتفع",
     "An average rating of at least 4.5 from at least 5 visible reviews.", "متوسط تقييم 4.5 على الأقل من 5 تقييمات ظاهرة على الأقل.", "star", "AUTOMATIC"),
    ("PREMIUM", "QUALITY", ["DONATOR"], "Premium", "متميّزة",
     "Rated 4.5 or more in at least 10 reviews, with at least 20 completed donations; approved by an administrator.",
     "تقييم 4.5 أو أكثر في 10 تقييمات على الأقل مع 20 تبرعاً مكتملاً على الأقل؛ بموافقة المشرف.", "workspace_premium", "RECOMMENDED"),
    ("TOP_CONTRIBUTOR", "CONTRIBUTION", ["DONATOR"], "Top Contributor", "من أبرز المساهمين",
     "Among the top donors of the last completed quarter.", "من أبرز المتبرعين في آخر ربع سنة مكتمل.", "emoji_events", "AUTOMATIC"),
]


def upgrade() -> None:
    tag = op.create_table('tag',
    sa.Column('code', sa.String(length=20), nullable=False),
    sa.Column('tag_group', sa.String(length=15), nullable=False),
    sa.Column('applies_to', postgresql.ARRAY(sa.String(length=20)), nullable=False),
    sa.Column('name_en', sa.String(length=60), nullable=False),
    sa.Column('name_ar', sa.String(length=60), nullable=False),
    sa.Column('description_en', sa.String(length=300), nullable=False),
    sa.Column('description_ar', sa.String(length=300), nullable=False),
    sa.Column('icon', sa.String(length=40), nullable=False),
    sa.Column('mode', sa.String(length=15), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("code IN ('VERIFIED','HIGHLY_RATED','PREMIUM','TOP_CONTRIBUTOR')", name=op.f('ck_tag_code')),
    sa.CheckConstraint("tag_group IN ('QUALITY','CONTRIBUTION')", name=op.f('ck_tag_group')),
    sa.CheckConstraint("mode IN ('AUTOMATIC','RECOMMENDED','DERIVED')", name=op.f('ck_tag_mode')),
    sa.CheckConstraint("(code = 'VERIFIED') = (mode = 'DERIVED')", name=op.f('ck_tag_verified_derived')),
    sa.PrimaryKeyConstraint('code', name=op.f('pk_tag'))
    )
    op.bulk_insert(tag, [
        {"code": c, "tag_group": g, "applies_to": a, "name_en": ne, "name_ar": na, "description_en": de, "description_ar": da, "icon": i,
         "mode": m, "version": 1, "updated_at": datetime.now(UTC)}
        for c, g, a, ne, na, de, da, i, m in TAGS
    ])
    op.create_table('tag_reassessment_run',
    sa.Column('period_key', sa.String(length=12), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('finished_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('counts', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('RUNNING','DONE')", name=op.f('ck_tag_reassessment_run_status')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tag_reassessment_run'))
    )
    op.create_index('tag_reassessment_run_period_uq', 'tag_reassessment_run', ['period_key'], unique=True)
    op.create_table('tag_assignment',
    sa.Column('account_id', sa.Uuid(), nullable=False),
    sa.Column('tag_code', sa.String(length=20), nullable=False),
    sa.Column('source', sa.String(length=15), nullable=False),
    sa.Column('run_id', sa.Uuid(), nullable=True),
    sa.Column('decided_by', sa.Uuid(), nullable=True),
    sa.Column('assigned_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('removed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('removed_reason', sa.String(length=20), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("source IN ('AUTOMATIC','APPROVED')", name=op.f('ck_tag_assignment_source')),
    sa.CheckConstraint("removed_reason IS NULL OR removed_reason IN ('CRITERIA','REVOKED','APPROVED_REMOVAL')", name=op.f('ck_tag_assignment_removed_reason')),
    sa.CheckConstraint('(removed_at IS NULL) = (removed_reason IS NULL)', name=op.f('ck_tag_assignment_removed_pair')),
    sa.CheckConstraint("tag_code <> 'VERIFIED'", name=op.f('ck_tag_assignment_not_verified')),
    sa.ForeignKeyConstraint(['account_id'], ['account.id'], name=op.f('fk_tag_assignment_account_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['decided_by'], ['account.id'], name=op.f('fk_tag_assignment_decided_by_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['run_id'], ['tag_reassessment_run.id'], name=op.f('fk_tag_assignment_run_id_tag_reassessment_run'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['tag_code'], ['tag.code'], name=op.f('fk_tag_assignment_tag_code_tag'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tag_assignment'))
    )
    op.create_index(op.f('ix_tag_assignment_account_id'), 'tag_assignment', ['account_id'], unique=False)
    op.create_index('tag_assignment_open_uq', 'tag_assignment', ['account_id', 'tag_code'], unique=True, postgresql_where=sa.text('removed_at IS NULL'))
    op.create_table('tag_revocation',
    sa.Column('account_id', sa.Uuid(), nullable=False),
    sa.Column('tag_code', sa.String(length=20), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=False),
    sa.Column('revoked_by', sa.Uuid(), nullable=False),
    sa.Column('re_enabled_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('re_enabled_by', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint('char_length(reason) BETWEEN 1 AND 500', name=op.f('ck_tag_revocation_reason_length')),
    sa.CheckConstraint('(re_enabled_at IS NULL) = (re_enabled_by IS NULL)', name=op.f('ck_tag_revocation_re_enabled_pair')),
    sa.ForeignKeyConstraint(['account_id'], ['account.id'], name=op.f('fk_tag_revocation_account_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['re_enabled_by'], ['account.id'], name=op.f('fk_tag_revocation_re_enabled_by_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['revoked_by'], ['account.id'], name=op.f('fk_tag_revocation_revoked_by_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['tag_code'], ['tag.code'], name=op.f('fk_tag_revocation_tag_code_tag'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tag_revocation'))
    )
    op.create_index(op.f('ix_tag_revocation_account_id'), 'tag_revocation', ['account_id'], unique=False)
    op.create_index('tag_revocation_active_uq', 'tag_revocation', ['account_id', 'tag_code'], unique=True, postgresql_where=sa.text('re_enabled_at IS NULL'))
    op.create_table('tag_recommendation',
    sa.Column('account_id', sa.Uuid(), nullable=False),
    sa.Column('tag_code', sa.String(length=20), nullable=False),
    sa.Column('action', sa.String(length=10), nullable=False),
    sa.Column('status', sa.String(length=15), nullable=False),
    sa.Column('run_id', sa.Uuid(), nullable=True),
    sa.Column('decided_by', sa.Uuid(), nullable=True),
    sa.Column('decided_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("action IN ('ADD','REMOVE')", name=op.f('ck_tag_recommendation_action')),
    sa.CheckConstraint("status IN ('PENDING','APPROVED','DISMISSED','SUPERSEDED')", name=op.f('ck_tag_recommendation_status')),
    sa.CheckConstraint("(status IN ('APPROVED','DISMISSED')) = (decided_by IS NOT NULL)", name=op.f('ck_tag_recommendation_decided_pair')),
    sa.ForeignKeyConstraint(['account_id'], ['account.id'], name=op.f('fk_tag_recommendation_account_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['decided_by'], ['account.id'], name=op.f('fk_tag_recommendation_decided_by_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['run_id'], ['tag_reassessment_run.id'], name=op.f('fk_tag_recommendation_run_id_tag_reassessment_run'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['tag_code'], ['tag.code'], name=op.f('fk_tag_recommendation_tag_code_tag'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tag_recommendation'))
    )
    op.create_index(op.f('ix_tag_recommendation_account_id'), 'tag_recommendation', ['account_id'], unique=False)
    op.create_index('ix_tag_recommendation_status_created', 'tag_recommendation', ['status', 'created_at'], unique=False)
    op.create_index('tag_recommendation_pending_uq', 'tag_recommendation', ['account_id', 'tag_code', 'action'], unique=True,
                    postgresql_where=sa.text("status = 'PENDING'"))


def downgrade() -> None:
    op.drop_table('tag_recommendation')
    op.drop_table('tag_revocation')
    op.drop_table('tag_assignment')
    op.drop_index('tag_reassessment_run_period_uq', table_name='tag_reassessment_run')
    op.drop_table('tag_reassessment_run')
    op.drop_table('tag')
