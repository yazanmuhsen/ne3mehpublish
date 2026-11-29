"""thc (2.7): handoff_confirmation, donation_progress, donation_outcome

Revision ID: 0010
Revises: 0009
Create Date: 2026-11-30

SD §6: one confirmation per side (UNIQUE match + side) with answer/quantity/reason checks; one outcome per
donation; timers and the Under Review episode on donation_progress; confirmations and outcomes are
append-only (GR-10, GR-11).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only


revision = '0010'
down_revision = '0009'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('donation_outcome',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('outcome', sa.String(length=20), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_donation_outcome_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_donation_outcome_actor_type')),
    sa.CheckConstraint("outcome <> 'FAILED_COLLECTION' OR reason IS NOT NULL", name=op.f('ck_donation_outcome_failed_reason')),
    sa.CheckConstraint("outcome IN ('COMPLETED','FAILED_COLLECTION','CANCELLED')", name=op.f('ck_donation_outcome_outcome')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_donation_outcome_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('match_id', name=op.f('pk_donation_outcome'))
    )
    op.create_table('donation_progress',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('first_confirmation_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('review_deadline_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('confirmation_reminder_sent_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('reminder_24_sent_for', sa.DateTime(timezone=True), nullable=True),
    sa.Column('reminder_2_sent_for', sa.DateTime(timezone=True), nullable=True),
    sa.Column('confirm_donor_sent_for', sa.DateTime(timezone=True), nullable=True),
    sa.Column('confirm_receiver_sent_for', sa.DateTime(timezone=True), nullable=True),
    sa.Column('under_review_since', sa.DateTime(timezone=True), nullable=True),
    sa.Column('under_review_route', sa.String(length=40), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("under_review_route IS NULL OR under_review_route IN ('CONFIRMATION_TIMEOUT','DID_NOT_HAPPEN','CONFLICT','NO_CONFIRMATION_AFTER_AGREED_TIME','NO_ARRANGEMENT','ADMIN_REPORT')", name=op.f('ck_donation_progress_route')),
    sa.CheckConstraint('(under_review_since IS NULL) = (under_review_route IS NULL)', name=op.f('ck_donation_progress_episode')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_donation_progress_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('match_id', name=op.f('pk_donation_progress'))
    )
    op.create_table('handoff_confirmation',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('side', sa.String(length=10), nullable=False),
    sa.Column('answer', sa.String(length=20), nullable=False),
    sa.Column('received_quantity', sa.Numeric(precision=8, scale=2), nullable=True),
    sa.Column('note', sa.String(length=500), nullable=True),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_id', sa.Uuid(), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(answer = 'RECEIVED') = (received_quantity IS NOT NULL)", name=op.f('ck_handoff_confirmation_received_quantity')),
    sa.CheckConstraint("(side = 'DONOR' AND answer IN ('HANDED_OVER','DID_NOT_HAPPEN')) OR (side = 'RECEIVER' AND answer IN ('RECEIVED','DID_NOT_HAPPEN'))", name=op.f('ck_handoff_confirmation_side_answer')),
    sa.CheckConstraint("answer <> 'DID_NOT_HAPPEN' OR reason IS NOT NULL", name=op.f('ck_handoff_confirmation_reason_when_negative')),
    sa.CheckConstraint("side IN ('DONOR','RECEIVER')", name=op.f('ck_handoff_confirmation_side')),
    sa.CheckConstraint('received_quantity IS NULL OR received_quantity > 0', name=op.f('ck_handoff_confirmation_received_positive')),
    sa.ForeignKeyConstraint(['actor_id'], ['account.id'], name=op.f('fk_handoff_confirmation_actor_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_handoff_confirmation_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_handoff_confirmation')),
    sa.UniqueConstraint('match_id', 'side', name='handoff_confirmation_side_uq')
    )
    op.create_index(op.f('ix_handoff_confirmation_match_id'), 'handoff_confirmation', ['match_id'], unique=False)

    for table in ('handoff_confirmation', 'donation_outcome'):
        make_append_only(table)

def downgrade() -> None:
    for table in ('handoff_confirmation', 'donation_outcome'):
        drop_append_only(table)
    op.drop_index(op.f('ix_handoff_confirmation_match_id'), table_name='handoff_confirmation')
    op.drop_table('handoff_confirmation')
    op.drop_table('donation_progress')
    op.drop_table('donation_outcome')
