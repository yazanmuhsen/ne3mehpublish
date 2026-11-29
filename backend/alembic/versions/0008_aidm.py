"""aidm (2.5): donation_match, match_status_log, matching_run, deferred_pair, matching_retry_state

Revision ID: 0008
Revises: 0007
Create Date: 2026-11-29

SD §6: one open-or-confirmed match per pair (match_pair_open_uq), one CONFIRMED per offer
(match_offer_confirmed_uq), an offer confirmed at most once (match_offer_ever_confirmed_uq), cancel
reasons (incl. the post-confirmation ones), stored score breakdown checks, one QUEUED run per target
(coalesced, P8), one PENDING deferred row per pair (BR-AIDM-30), the single retry-state row, and the
append-only match_status_log (GR-10).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only


revision = '0008'
down_revision = '0007'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('matching_retry_state',
    sa.Column('id', sa.SmallInteger(), nullable=False),
    sa.Column('ai_available', sa.Boolean(), nullable=False),
    sa.Column('wait_step', sa.SmallInteger(), nullable=False),
    sa.Column('next_check_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('last_check_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('down_since', sa.DateTime(timezone=True), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint('id = 1', name=op.f('ck_matching_retry_state_single_row')),
    sa.CheckConstraint('wait_step BETWEEN 0 AND 4', name=op.f('ck_matching_retry_state_wait_step')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_matching_retry_state'))
    )
    op.create_table('matching_run',
    sa.Column('kind', sa.String(length=10), nullable=False),
    sa.Column('target_id', sa.Uuid(), nullable=True),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('attempts', sa.Integer(), nullable=False),
    sa.Column('lease_until', sa.DateTime(timezone=True), nullable=True),
    sa.Column('settings_version', sa.Integer(), nullable=True),
    sa.Column('started_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('finished_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('proposals_created', sa.Integer(), nullable=False),
    sa.Column('last_error', sa.String(length=500), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("kind = 'RETRY' OR target_id IS NOT NULL", name=op.f('ck_matching_run_target')),
    sa.CheckConstraint("kind IN ('OFFER','REQUEST','ACCOUNT','RETRY')", name=op.f('ck_matching_run_kind')),
    sa.CheckConstraint("status IN ('QUEUED','RUNNING','DONE','FAILED')", name=op.f('ck_matching_run_status')),
    sa.CheckConstraint('attempts >= 0', name=op.f('ck_matching_run_attempts')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_matching_run'))
    )
    op.create_index('ix_matching_run_due', 'matching_run', ['status', 'created_at'], unique=False, postgresql_where=sa.text("status IN ('QUEUED','RUNNING')"))
    op.create_index('matching_run_queued_uq', 'matching_run', ['kind', 'target_id'], unique=True, postgresql_where=sa.text("status = 'QUEUED'"))
    op.create_table('donation_match',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('donor_id', sa.Uuid(), nullable=False),
    sa.Column('receiver_id', sa.Uuid(), nullable=False),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('cancel_reason', sa.String(length=30), nullable=True),
    sa.Column('reject_reason', sa.String(length=500), nullable=True),
    sa.Column('donor_accepted_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('receiver_accepted_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('score', sa.Numeric(precision=5, scale=2), nullable=False),
    sa.Column('comp_s', sa.Numeric(precision=5, scale=4), nullable=False),
    sa.Column('comp_q', sa.Numeric(precision=5, scale=4), nullable=False),
    sa.Column('comp_l', sa.Numeric(precision=5, scale=4), nullable=False),
    sa.Column('comp_a', sa.Numeric(precision=5, scale=4), nullable=False),
    sa.Column('comp_u', sa.Numeric(precision=5, scale=4), nullable=False),
    sa.Column('w_s', sa.SmallInteger(), nullable=False),
    sa.Column('w_q', sa.SmallInteger(), nullable=False),
    sa.Column('w_l', sa.SmallInteger(), nullable=False),
    sa.Column('w_a', sa.SmallInteger(), nullable=False),
    sa.Column('w_u', sa.SmallInteger(), nullable=False),
    sa.Column('min_score_used', sa.SmallInteger(), nullable=False),
    sa.Column('quantity_fit', sa.String(length=20), nullable=False),
    sa.Column('suitability_source', sa.String(length=20), nullable=False),
    sa.Column('ai_reason', sa.String(length=200), nullable=True),
    sa.Column('distance_km', sa.Numeric(precision=7, scale=2), nullable=False),
    sa.Column('offer_version_used', sa.Integer(), nullable=False),
    sa.Column('request_version_used', sa.Integer(), nullable=False),
    sa.Column('remaining_used', sa.Numeric(precision=8, scale=2), nullable=False),
    sa.Column('best_overlap_date', sa.Date(), nullable=False),
    sa.Column('best_overlap_start', sa.Time(), nullable=False),
    sa.Column('best_overlap_end', sa.Time(), nullable=False),
    sa.Column('best_overlap_minutes', sa.Integer(), nullable=False),
    sa.Column('viable_until', sa.DateTime(timezone=True), nullable=False),
    sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('confirmed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('counted_quantity', sa.Numeric(precision=8, scale=2), nullable=True),
    sa.Column('explanation_source', sa.String(length=10), nullable=False),
    sa.Column('explanation_status', sa.String(length=10), nullable=False),
    sa.Column('explanation_en', sa.String(length=300), nullable=True),
    sa.Column('explanation_ar', sa.String(length=300), nullable=True),
    sa.Column('run_id', sa.Uuid(), nullable=True),
    sa.Column('closed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.CheckConstraint("(status = 'CANCELLED') = (cancel_reason IS NOT NULL)", name=op.f('ck_donation_match_cancel_reason_when_cancelled')),
    sa.CheckConstraint("NOT (status = 'CANCELLED' AND confirmed_at IS NOT NULL) OR cancel_reason IN ('CANCELLED_BY_DONOR','CANCELLED_BY_ADMIN')", name=op.f('ck_donation_match_post_confirm_cancel_reason')),
    sa.CheckConstraint("cancel_reason IS NULL OR cancel_reason IN ('OFFER_EDITED','OFFER_CANCELLED','OFFER_EXPIRED','REQUEST_EDITED','REQUEST_CLOSED','REQUEST_EXPIRED','ACCOUNT_RESTRICTED','COMPETING_OFFER_MATCHED','REQUEST_FULLY_COVERED','COLLECTION_WINDOW_ENDED','CANCELLED_BY_DONOR','CANCELLED_BY_ADMIN')", name=op.f('ck_donation_match_cancel_reason')),
    sa.CheckConstraint("explanation_source IN ('AI','TEMPLATE')", name=op.f('ck_donation_match_explanation_source')),
    sa.CheckConstraint("explanation_status IN ('PENDING','DONE')", name=op.f('ck_donation_match_explanation_status')),
    sa.CheckConstraint("quantity_fit IN ('PARTIAL','FULL','OVERSIZED','DIFFERENT_UNIT')", name=op.f('ck_donation_match_quantity_fit')),
    sa.CheckConstraint("status IN ('PENDING','DONOR_ACCEPTED','RECEIVER_ACCEPTED','CONFIRMED','COMPLETED','REJECTED','EXPIRED','CANCELLED')", name=op.f('ck_donation_match_status')),
    sa.CheckConstraint("status NOT IN ('CONFIRMED','COMPLETED') OR (confirmed_at IS NOT NULL AND counted_quantity IS NOT NULL)", name=op.f('ck_donation_match_confirmed_fields')),
    sa.CheckConstraint("suitability_source IN ('AI','CATEGORY_ONLY','FALLBACK')", name=op.f('ck_donation_match_suitability_source')),
    sa.CheckConstraint('comp_s BETWEEN 0 AND 1 AND comp_q BETWEEN 0 AND 1 AND comp_l BETWEEN 0 AND 1 AND comp_a BETWEEN 0 AND 1 AND comp_u BETWEEN 0 AND 1', name=op.f('ck_donation_match_components_range')),
    sa.CheckConstraint('counted_quantity IS NULL OR counted_quantity >= 0', name=op.f('ck_donation_match_counted')),
    sa.CheckConstraint('donor_id <> receiver_id', name=op.f('ck_donation_match_two_parties')),
    sa.CheckConstraint('score >= 0 AND score <= 100', name=op.f('ck_donation_match_score_range')),
    sa.CheckConstraint('w_s + w_q + w_l + w_a + w_u = 100', name=op.f('ck_donation_match_weights_total')),
    sa.ForeignKeyConstraint(['donor_id'], ['account.id'], name=op.f('fk_donation_match_donor_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_donation_match_offer_id_offer'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['receiver_id'], ['account.id'], name=op.f('fk_donation_match_receiver_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_donation_match_request_id_request'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['run_id'], ['matching_run.id'], name=op.f('fk_donation_match_run_id_matching_run'), ondelete='SET NULL'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_donation_match'))
    )
    op.create_index('ix_match_donor_created', 'donation_match', ['donor_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_match_open_closing', 'donation_match', ['status', 'expires_at'], unique=False, postgresql_where=sa.text("status IN ('PENDING','DONOR_ACCEPTED','RECEIVER_ACCEPTED')"))
    op.create_index('ix_match_receiver_created', 'donation_match', ['receiver_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_match_request', 'donation_match', ['request_id'], unique=False)
    op.create_index('match_offer_confirmed_uq', 'donation_match', ['offer_id'], unique=True, postgresql_where=sa.text("status = 'CONFIRMED'"))
    op.create_index('match_offer_ever_confirmed_uq', 'donation_match', ['offer_id'], unique=True, postgresql_where=sa.text('confirmed_at IS NOT NULL'))
    op.create_index('match_pair_open_uq', 'donation_match', ['offer_id', 'request_id'], unique=True, postgresql_where=sa.text("status IN ('PENDING','DONOR_ACCEPTED','RECEIVER_ACCEPTED','CONFIRMED')"))
    op.create_table('deferred_pair',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('invalid_attempts', sa.Integer(), nullable=False),
    sa.Column('next_try_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('resolved_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('match_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('PENDING','RESOLVED_PROPOSED','RESOLVED_NO_MATCH','RESOLVED_FALLBACK','INELIGIBLE')", name=op.f('ck_deferred_pair_status')),
    sa.CheckConstraint('invalid_attempts BETWEEN 0 AND 3', name=op.f('ck_deferred_pair_invalid_attempts')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_deferred_pair_match_id_donation_match'), ondelete='SET NULL'),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_deferred_pair_offer_id_offer'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_deferred_pair_request_id_request'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_deferred_pair'))
    )
    op.create_index('deferred_pair_pending_uq', 'deferred_pair', ['offer_id', 'request_id'], unique=True, postgresql_where=sa.text("status = 'PENDING'"))
    op.create_index('ix_deferred_pair_due', 'deferred_pair', ['next_try_at'], unique=False, postgresql_where=sa.text("status = 'PENDING'"))
    op.create_table('match_status_log',
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('cancel_reason', sa.String(length=30), nullable=True),
    sa.Column('from_status', sa.String(length=40), nullable=True),
    sa.Column('to_status', sa.String(length=40), nullable=False),
    sa.Column('event', sa.String(length=60), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_match_status_log_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_match_status_log_actor_type')),
    sa.ForeignKeyConstraint(['match_id'], ['donation_match.id'], name=op.f('fk_match_status_log_match_id_donation_match'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_match_status_log'))
    )
    op.create_index(op.f('ix_match_status_log_match_id'), 'match_status_log', ['match_id'], unique=False)

    make_append_only('match_status_log')
    op.execute("INSERT INTO matching_retry_state (id, ai_available, wait_step, updated_at) VALUES (1, true, 0, now())")

def downgrade() -> None:
    drop_append_only('match_status_log')
    op.drop_index(op.f('ix_match_status_log_match_id'), table_name='match_status_log')
    op.drop_table('match_status_log')
    op.drop_index('ix_deferred_pair_due', table_name='deferred_pair', postgresql_where=sa.text("status = 'PENDING'"))
    op.drop_index('deferred_pair_pending_uq', table_name='deferred_pair', postgresql_where=sa.text("status = 'PENDING'"))
    op.drop_table('deferred_pair')
    op.drop_index('match_pair_open_uq', table_name='donation_match', postgresql_where=sa.text("status IN ('PENDING','DONOR_ACCEPTED','RECEIVER_ACCEPTED','CONFIRMED')"))
    op.drop_index('match_offer_ever_confirmed_uq', table_name='donation_match', postgresql_where=sa.text('confirmed_at IS NOT NULL'))
    op.drop_index('match_offer_confirmed_uq', table_name='donation_match', postgresql_where=sa.text("status = 'CONFIRMED'"))
    op.drop_index('ix_match_request', table_name='donation_match')
    op.drop_index('ix_match_receiver_created', table_name='donation_match')
    op.drop_index('ix_match_open_closing', table_name='donation_match', postgresql_where=sa.text("status IN ('PENDING','DONOR_ACCEPTED','RECEIVER_ACCEPTED')"))
    op.drop_index('ix_match_donor_created', table_name='donation_match')
    op.drop_table('donation_match')
    op.drop_index('matching_run_queued_uq', table_name='matching_run', postgresql_where=sa.text("status = 'QUEUED'"))
    op.drop_index('ix_matching_run_due', table_name='matching_run', postgresql_where=sa.text("status IN ('QUEUED','RUNNING')"))
    op.drop_table('matching_run')
    op.drop_table('matching_retry_state')
