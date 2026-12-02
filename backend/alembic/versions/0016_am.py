"""am (2.11): report_note; no-arrangement limit in hours; per-donation timer settings

Revision ID: 0016
Revises: 0015
Create Date: 2026-12-02

FR-AM-03: internal, append-only report notes.
Part I §6 ("24 h–30 days"): platform_settings.no_arrangement_limit_days → no_arrangement_limit_hours (× 24).
Part I §6 ("applied to records created afterwards"): donation_progress keeps the handoff timer settings of its confirmation.
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only

revision = '0016'
down_revision = '0015'
branch_labels = None
depends_on = None

_TIMERS = ('cfg_reminder_first_hours', 'cfg_reminder_second_hours', 'cfg_confirmation_reminder_hours', 'cfg_under_review_limit_hours',
           'cfg_no_confirmation_hours', 'cfg_no_arrangement_hours')


def upgrade() -> None:
    op.create_table('report_note',
    sa.Column('report_id', sa.Uuid(), nullable=False),
    sa.Column('admin_id', sa.Uuid(), nullable=False),
    sa.Column('body', sa.String(length=1000), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint('char_length(body) BETWEEN 1 AND 1000', name=op.f('ck_report_note_body_length')),
    sa.ForeignKeyConstraint(['admin_id'], ['account.id'], name=op.f('fk_report_note_admin_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['report_id'], ['report.id'], name=op.f('fk_report_note_report_id_report'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_report_note'))
    )
    op.create_index(op.f('ix_report_note_report_id'), 'report_note', ['report_id'], unique=False)
    make_append_only('report_note')

    op.add_column('platform_settings', sa.Column('no_arrangement_limit_hours', sa.Integer(), nullable=True))
    op.execute("UPDATE platform_settings SET no_arrangement_limit_hours = no_arrangement_limit_days * 24")
    op.alter_column('platform_settings', 'no_arrangement_limit_hours', nullable=False)
    op.drop_column('platform_settings', 'no_arrangement_limit_days')  # its 1–30 check goes with it
    op.create_check_constraint('ck_platform_settings_no_arrangement_limit_hours', 'platform_settings',
                               'no_arrangement_limit_hours BETWEEN 24 AND 720')

    for c in _TIMERS:
        op.add_column('donation_progress', sa.Column(c, sa.Integer(), nullable=True))


def downgrade() -> None:
    for c in _TIMERS:
        op.drop_column('donation_progress', c)
    op.add_column('platform_settings', sa.Column('no_arrangement_limit_days', sa.Integer(), nullable=True))
    op.execute("UPDATE platform_settings SET no_arrangement_limit_days = GREATEST(1, no_arrangement_limit_hours / 24)")
    op.alter_column('platform_settings', 'no_arrangement_limit_days', nullable=False)
    op.drop_constraint('ck_platform_settings_no_arrangement_limit_hours', 'platform_settings', type_='check')
    op.drop_column('platform_settings', 'no_arrangement_limit_hours')
    op.execute('ALTER TABLE platform_settings ADD CONSTRAINT ck_platform_settings_no_arrangement_limit_days CHECK (no_arrangement_limit_days BETWEEN 1 AND 30)')
    drop_append_only('report_note')
    op.drop_index(op.f('ix_report_note_report_id'), table_name='report_note')
    op.drop_table('report_note')
