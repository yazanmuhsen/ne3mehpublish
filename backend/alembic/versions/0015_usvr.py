"""usvr (2.16): opportunity (+ status log, edit), application (+ status log)

Revision ID: 0015
Revises: 0014
Create Date: 2026-12-01

D-18: charities publish Opportunities, providers submit Applications; one per provider per opportunity (06.3);
no participant data (NFR-PRIV-02). Logs and edits are append-only (GR-10).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

from app.core.migration_ops import drop_append_only, make_append_only

revision = '0015'
down_revision = '0014'
branch_labels = None
depends_on = None


def _status_log(name: str, fk: str, target: str) -> None:
    op.create_table(name,
    sa.Column(fk, sa.Uuid(), nullable=False),
    sa.Column('from_status', sa.String(length=40), nullable=True),
    sa.Column('to_status', sa.String(length=40), nullable=False),
    sa.Column('event', sa.String(length=60), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f(f'ck_{name}_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f(f'ck_{name}_actor_type')),
    sa.ForeignKeyConstraint([fk], [f'{target}.id'], name=op.f(f'fk_{name}_{fk}_{target}'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f(f'pk_{name}'))
    )
    op.create_index(op.f(f'ix_{name}_{fk}'), name, [fk], unique=False)
    make_append_only(name)


def upgrade() -> None:
    op.create_table('opportunity',
    sa.Column('charity_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.Column('title', sa.String(length=100), nullable=False),
    sa.Column('activity_description', sa.String(length=1000), nullable=False),
    sa.Column('responsibilities', sa.String(length=1000), nullable=False),
    sa.Column('volunteers_needed', sa.Integer(), nullable=False),
    sa.Column('address_text', sa.String(length=200), nullable=False),
    sa.Column('latitude', sa.Float(), nullable=False),
    sa.Column('longitude', sa.Float(), nullable=False),
    sa.Column('date', sa.Date(), nullable=False),
    sa.Column('start_time', sa.Time(), nullable=False),
    sa.Column('end_time', sa.Time(), nullable=False),
    sa.Column('required_skills', sa.String(length=300), nullable=True),
    sa.Column('minimum_age', sa.Integer(), nullable=True),
    sa.Column('cancel_reason', sa.String(length=500), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('OPEN','FILLED','COMPLETED','CANCELLED')", name=op.f('ck_opportunity_status')),
    sa.CheckConstraint('char_length(title) BETWEEN 5 AND 100', name=op.f('ck_opportunity_title_length')),
    sa.CheckConstraint('char_length(activity_description) BETWEEN 1 AND 1000', name=op.f('ck_opportunity_activity_length')),
    sa.CheckConstraint('char_length(responsibilities) BETWEEN 1 AND 1000', name=op.f('ck_opportunity_responsibilities_length')),
    sa.CheckConstraint('volunteers_needed BETWEEN 1 AND 500', name=op.f('ck_opportunity_needed_range')),
    sa.CheckConstraint('end_time > start_time', name=op.f('ck_opportunity_time_order')),
    sa.CheckConstraint('required_skills IS NULL OR char_length(required_skills) <= 300', name=op.f('ck_opportunity_skills_length')),
    sa.CheckConstraint('minimum_age IS NULL OR minimum_age BETWEEN 5 AND 99', name=op.f('ck_opportunity_age_range')),
    sa.CheckConstraint('latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180', name=op.f('ck_opportunity_location_range')),
    sa.CheckConstraint("(status = 'CANCELLED') = (cancel_reason IS NOT NULL)", name=op.f('ck_opportunity_cancel_reason')),
    sa.ForeignKeyConstraint(['charity_id'], ['account.id'], name=op.f('fk_opportunity_charity_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_opportunity'))
    )
    op.create_index(op.f('ix_opportunity_charity_id'), 'opportunity', ['charity_id'], unique=False)
    op.create_index('ix_opportunity_status_date', 'opportunity', ['status', 'date'], unique=False)
    op.create_index('opportunity_client_request_uq', 'opportunity', ['charity_id', 'client_request_id'], unique=True)
    _status_log('opportunity_status_log', 'opportunity_id', 'opportunity')
    op.create_table('opportunity_edit',
    sa.Column('opportunity_id', sa.Uuid(), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=False),
    sa.Column('old_values', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('new_values', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.ForeignKeyConstraint(['actor_id'], ['account.id'], name=op.f('fk_opportunity_edit_actor_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['opportunity_id'], ['opportunity.id'], name=op.f('fk_opportunity_edit_opportunity_id_opportunity'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_opportunity_edit'))
    )
    op.create_index(op.f('ix_opportunity_edit_opportunity_id'), 'opportunity_edit', ['opportunity_id'], unique=False)
    make_append_only('opportunity_edit')
    op.create_table('application',
    sa.Column('opportunity_id', sa.Uuid(), nullable=False),
    sa.Column('provider_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('participant_count', sa.Integer(), nullable=False),
    sa.Column('note', sa.String(length=500), nullable=True),
    sa.Column('contact_name', sa.String(length=100), nullable=False),
    sa.Column('contact_phone', sa.String(length=16), nullable=False),
    sa.Column('declaration_accepted', sa.Boolean(), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('decision_reason', sa.String(length=500), nullable=True),
    sa.Column('attended_count', sa.Integer(), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('PENDING','ACCEPTED','REJECTED','WITHDRAWN','CANCELLED','CLOSED')", name=op.f('ck_application_status')),
    sa.CheckConstraint('participant_count BETWEEN 1 AND 500', name=op.f('ck_application_count_range')),
    sa.CheckConstraint('note IS NULL OR char_length(note) <= 500', name=op.f('ck_application_note_length')),
    sa.CheckConstraint('char_length(contact_name) BETWEEN 2 AND 100', name=op.f('ck_application_contact_name_length')),
    sa.CheckConstraint("contact_phone ~ '^\\+?[0-9]{8,15}$'", name=op.f('ck_application_contact_phone_format')),
    sa.CheckConstraint('declaration_accepted', name=op.f('ck_application_declaration')),
    sa.CheckConstraint("attended_count IS NULL OR (attended_count BETWEEN 0 AND participant_count AND status = 'ACCEPTED')", name=op.f('ck_application_attended_range')),
    sa.CheckConstraint('decision_reason IS NULL OR char_length(decision_reason) <= 500', name=op.f('ck_application_reason_length')),
    sa.ForeignKeyConstraint(['opportunity_id'], ['opportunity.id'], name=op.f('fk_application_opportunity_id_opportunity'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['provider_id'], ['account.id'], name=op.f('fk_application_provider_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_application'))
    )
    op.create_index(op.f('ix_application_opportunity_id'), 'application', ['opportunity_id'], unique=False)
    op.create_index(op.f('ix_application_provider_id'), 'application', ['provider_id'], unique=False)
    op.create_index('application_provider_uq', 'application', ['opportunity_id', 'provider_id'], unique=True)
    op.create_index('application_client_request_uq', 'application', ['provider_id', 'client_request_id'], unique=True)
    _status_log('application_status_log', 'application_id', 'application')


def downgrade() -> None:
    for t in ('application_status_log', 'opportunity_edit', 'opportunity_status_log'):
        drop_append_only(t)
    op.drop_table('application_status_log')
    op.drop_table('application')
    op.drop_table('opportunity_edit')
    op.drop_table('opportunity_status_log')
    op.drop_table('opportunity')
