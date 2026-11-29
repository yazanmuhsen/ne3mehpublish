"""dcc (2.6): message, arrangement, arrangement_log, handoff_contact, report, report_status_log

Revision ID: 0009
Revises: 0008
Create Date: 2026-11-30

SD §6: idempotent messages and reports per sender (client_request_id), one unresolved DONATION report
per reporter per donation (report_open_donation_uq), arrangement checks, the handoff-contact phone format
(BR-OVAM-04); messages and logs append-only (FR-DCC-05, GR-10).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only
from sqlalchemy.dialects import postgresql

revision = '0009'
down_revision = '0008'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('arrangement',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.Column('proposed_by_side', sa.String(length=10), nullable=False),
    sa.Column('proposed_by_id', sa.Uuid(), nullable=False),
    sa.Column('p_method', sa.String(length=20), nullable=False),
    sa.Column('p_date', sa.Date(), nullable=False),
    sa.Column('p_time', sa.Time(), nullable=False),
    sa.Column('p_location', sa.String(length=200), nullable=False),
    sa.Column('p_notes', sa.String(length=500), nullable=True),
    sa.Column('agreed_method', sa.String(length=20), nullable=True),
    sa.Column('agreed_date', sa.Date(), nullable=True),
    sa.Column('agreed_time', sa.Time(), nullable=True),
    sa.Column('agreed_location', sa.String(length=200), nullable=True),
    sa.Column('agreed_notes', sa.String(length=500), nullable=True),
    sa.Column('agreed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('reject_reason', sa.String(length=500), nullable=True),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("agreed_method IS NULL OR agreed_method IN ('DONOR_DELIVERS','CHARITY_COLLECTS','OTHER')", name=op.f('ck_arrangement_agreed_method')),
    sa.CheckConstraint("p_method IN ('DONOR_DELIVERS','CHARITY_COLLECTS','OTHER')", name=op.f('ck_arrangement_p_method')),
    sa.CheckConstraint("proposed_by_side IN ('DONOR','RECEIVER')", name=op.f('ck_arrangement_proposed_by_side')),
    sa.CheckConstraint("status <> 'AGREED' OR agreed_at IS NOT NULL", name=op.f('ck_arrangement_agreed_values')),
    sa.CheckConstraint("status IN ('PROPOSED','AGREED','REJECTED')", name=op.f('ck_arrangement_status')),
    sa.CheckConstraint('(agreed_method IS NULL) = (agreed_at IS NULL)', name=op.f('ck_arrangement_agreed_together')),
    sa.CheckConstraint('version >= 1', name=op.f('ck_arrangement_version')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_arrangement_match_id_donation_match'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['proposed_by_id'], ['account.id'], name=op.f('fk_arrangement_proposed_by_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('match_id', name=op.f('pk_arrangement'))
    )
    op.create_table('arrangement_log',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('event', sa.String(length=20), nullable=False),
    sa.Column('side', sa.String(length=10), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=False),
    sa.Column('version_after', sa.Integer(), nullable=True),
    sa.Column('old_values', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('new_values', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("event IN ('PROPOSED','CHANGED','AGREED','REJECTED','CONTACT_SET')", name=op.f('ck_arrangement_log_event')),
    sa.CheckConstraint("side IN ('DONOR','RECEIVER')", name=op.f('ck_arrangement_log_side')),
    sa.ForeignKeyConstraint(['actor_id'], ['account.id'], name=op.f('fk_arrangement_log_actor_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_arrangement_log_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_arrangement_log'))
    )
    op.create_index(op.f('ix_arrangement_log_match_id'), 'arrangement_log', ['match_id'], unique=False)
    op.create_table('handoff_contact',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('side', sa.String(length=10), nullable=False),
    sa.Column('name', sa.String(length=100), nullable=False),
    sa.Column('phone', sa.String(length=16), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("phone ~ '^\\+?[0-9]{8,15}$'", name=op.f('ck_handoff_contact_phone_format')),
    sa.CheckConstraint("side IN ('DONOR','RECEIVER')", name=op.f('ck_handoff_contact_side')),
    sa.CheckConstraint('char_length(name) BETWEEN 2 AND 100', name=op.f('ck_handoff_contact_name_length')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_handoff_contact_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('match_id', 'side', name=op.f('pk_handoff_contact'))
    )
    op.create_table('message',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('sender_type', sa.String(length=20), nullable=False),
    sa.Column('sender_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('body', sa.Text(), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("sender_type IN ('ORGANIZATION','ADMIN')", name=op.f('ck_message_sender_type')),
    sa.CheckConstraint('char_length(body) BETWEEN 1 AND 1000', name=op.f('ck_message_body_length')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_message_match_id_donation_match'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['sender_id'], ['account.id'], name=op.f('fk_message_sender_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_message'))
    )
    op.create_index('ix_message_match_created', 'message', ['match_id', 'created_at'], unique=False)
    op.create_index('message_client_request_uq', 'message', ['sender_id', 'client_request_id'], unique=True)
    op.create_table('report',
    sa.Column('type', sa.String(length=10), nullable=False),
    sa.Column('match_id', sa.Uuid(), nullable=True),
    sa.Column('review_id', sa.Uuid(), nullable=True),
    sa.Column('reporter_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('problem_type', sa.String(length=20), nullable=True),
    sa.Column('description', sa.Text(), nullable=False),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('resolution', sa.String(length=1000), nullable=True),
    sa.Column('resolved_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(status = 'RESOLVED') = (resolved_at IS NOT NULL)", name=op.f('ck_report_resolved_at')),
    sa.CheckConstraint("problem_type IS NULL OR problem_type IN ('NO_SHOW','ITEM_MISMATCH','QUALITY_ISSUE','CONDUCT','OTHER')", name=op.f('ck_report_problem_type')),
    sa.CheckConstraint("status IN ('OPEN','UNDER_INVESTIGATION','RESOLVED')", name=op.f('ck_report_status')),
    sa.CheckConstraint("type <> 'DONATION' OR (match_id IS NOT NULL AND problem_type IS NOT NULL)", name=op.f('ck_report_donation_shape')),
    sa.CheckConstraint("type IN ('DONATION','REVIEW')", name=op.f('ck_report_type')),
    sa.CheckConstraint('char_length(description) BETWEEN 10 AND 1000', name=op.f('ck_report_description_length')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_report_match_id_donation_match'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['reporter_id'], ['account.id'], name=op.f('fk_report_reporter_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_report'))
    )
    op.create_index('ix_report_status_created', 'report', ['status', 'created_at'], unique=False)
    op.create_index('report_client_request_uq', 'report', ['reporter_id', 'client_request_id'], unique=True)
    op.create_index('report_open_donation_uq', 'report', ['match_id', 'reporter_id'], unique=True, postgresql_where=sa.text("type = 'DONATION' AND status <> 'RESOLVED'"))
    op.create_table('report_status_log',
    sa.Column('report_id', sa.Uuid(), nullable=False),
    sa.Column('from_status', sa.String(length=40), nullable=True),
    sa.Column('to_status', sa.String(length=40), nullable=False),
    sa.Column('event', sa.String(length=60), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_report_status_log_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_report_status_log_actor_type')),
    sa.ForeignKeyConstraint(['report_id'], ['report.id'], name=op.f('fk_report_status_log_report_id_report'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_report_status_log'))
    )
    op.create_index(op.f('ix_report_status_log_report_id'), 'report_status_log', ['report_id'], unique=False)

    for table in ('message', 'arrangement_log', 'report_status_log'):
        make_append_only(table)

def downgrade() -> None:
    for table in ('message', 'arrangement_log', 'report_status_log'):
        drop_append_only(table)
    op.drop_index(op.f('ix_report_status_log_report_id'), table_name='report_status_log')
    op.drop_table('report_status_log')
    op.drop_index('report_open_donation_uq', table_name='report', postgresql_where=sa.text("type = 'DONATION' AND status <> 'RESOLVED'"))
    op.drop_index('report_client_request_uq', table_name='report')
    op.drop_index('ix_report_status_created', table_name='report')
    op.drop_table('report')
    op.drop_index('message_client_request_uq', table_name='message')
    op.drop_index('ix_message_match_created', table_name='message')
    op.drop_table('message')
    op.drop_table('handoff_contact')
    op.drop_index(op.f('ix_arrangement_log_match_id'), table_name='arrangement_log')
    op.drop_table('arrangement_log')
    op.drop_table('arrangement')
