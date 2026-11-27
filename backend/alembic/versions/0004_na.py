"""na (2.8): notification (in-app record + push outbox), email_outbox, device_token

Revision ID: 0004
Revises: 0003
Create Date: 2026-11-27

SD ED-03/ED-04/ED-12: outbox rows written in the business transaction, unique per
(recipient, dedupe_key); device tokens unique by SHA-256 (a 4096-char token cannot be indexed).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('email_outbox',
    sa.Column('account_id', sa.Uuid(), nullable=False),
    sa.Column('event_code', sa.String(length=60), nullable=False),
    sa.Column('params', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('dedupe_key', sa.String(length=300), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('attempts', sa.Integer(), nullable=False),
    sa.Column('next_attempt_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('lease_until', sa.DateTime(timezone=True), nullable=True),
    sa.Column('last_error', sa.Text(), nullable=True),
    sa.Column('sent_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('finished_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(status = 'PENDING') = (finished_at IS NULL)", name=op.f('ck_email_outbox_finished')),
    sa.CheckConstraint("status IN ('PENDING','SENT','FAILED','SKIPPED')", name=op.f('ck_email_outbox_status')),
    sa.CheckConstraint('attempts >= 0', name=op.f('ck_email_outbox_attempts')),
    sa.ForeignKeyConstraint(['account_id'], ['account.id'], name=op.f('fk_email_outbox_account_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_email_outbox')),
    sa.UniqueConstraint('dedupe_key', name=op.f('uq_email_outbox_dedupe_key'))
    )
    op.create_index('ix_email_outbox_due', 'email_outbox', ['next_attempt_at'], unique=False, postgresql_where=sa.text("status = 'PENDING'"))
    op.create_table('notification',
    sa.Column('recipient_id', sa.Uuid(), nullable=False),
    sa.Column('event_code', sa.String(length=60), nullable=False),
    sa.Column('params', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('target_type', sa.String(length=40), nullable=True),
    sa.Column('target_id', sa.Uuid(), nullable=True),
    sa.Column('dedupe_key', sa.String(length=300), nullable=False),
    sa.Column('read_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('push_status', sa.String(length=10), nullable=False),
    sa.Column('push_attempts', sa.Integer(), nullable=False),
    sa.Column('push_next_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('push_lease_until', sa.DateTime(timezone=True), nullable=True),
    sa.Column('push_last_error', sa.Text(), nullable=True),
    sa.Column('push_sent_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("push_status IN ('PENDING','SENT','FAILED','SKIPPED')", name=op.f('ck_notification_push_status')),
    sa.CheckConstraint('(target_type IS NULL) = (target_id IS NULL)', name=op.f('ck_notification_target_pair')),
    sa.CheckConstraint('push_attempts >= 0', name=op.f('ck_notification_push_attempts')),
    sa.ForeignKeyConstraint(['recipient_id'], ['account.id'], name=op.f('fk_notification_recipient_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_notification')),
    sa.UniqueConstraint('recipient_id', 'dedupe_key', name='uq_notification_recipient_dedupe')
    )
    op.create_index('ix_notification_center', 'notification', ['recipient_id', sa.literal_column('created_at DESC'), sa.literal_column('id DESC')], unique=False)
    op.create_index('ix_notification_push_due', 'notification', ['push_next_at'], unique=False, postgresql_where=sa.text("push_status = 'PENDING'"))
    op.create_index('ix_notification_unread', 'notification', ['recipient_id'], unique=False, postgresql_where=sa.text('read_at IS NULL'))
    op.create_table('device_token',
    sa.Column('account_id', sa.Uuid(), nullable=False),
    sa.Column('token', sa.Text(), nullable=False),
    sa.Column('token_hash', sa.String(length=64), nullable=False),
    sa.Column('platform', sa.String(length=10), nullable=False),
    sa.Column('session_id', sa.Uuid(), nullable=True),
    sa.Column('last_registered_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("platform IN ('ANDROID','IOS')", name=op.f('ck_device_token_platform')),
    sa.CheckConstraint('char_length(token) BETWEEN 10 AND 4096', name=op.f('ck_device_token_token_length')),
    sa.ForeignKeyConstraint(['account_id'], ['account.id'], name=op.f('fk_device_token_account_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['session_id'], ['auth_session.id'], name=op.f('fk_device_token_session_id_auth_session'), ondelete='SET NULL'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_device_token')),
    sa.UniqueConstraint('token_hash', name=op.f('uq_device_token_token_hash'))
    )
    op.create_index('ix_device_token_account', 'device_token', ['account_id'], unique=False)


def downgrade() -> None:
    op.drop_index('ix_device_token_account', table_name='device_token')
    op.drop_table('device_token')
    op.drop_index('ix_notification_unread', table_name='notification', postgresql_where=sa.text('read_at IS NULL'))
    op.drop_index('ix_notification_push_due', table_name='notification', postgresql_where=sa.text("push_status = 'PENDING'"))
    op.drop_index('ix_notification_center', table_name='notification')
    op.drop_table('notification')
    op.drop_index('ix_email_outbox_due', table_name='email_outbox', postgresql_where=sa.text("status = 'PENDING'"))
    op.drop_table('email_outbox')
