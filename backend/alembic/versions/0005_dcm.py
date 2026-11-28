"""dcm (2.2): offer, offer_window, offer_photo, offer_status_log, offer_edit, offer_edit_change

Revision ID: 0005
Revises: 0004
Create Date: 2026-11-28

SD §6: offer checks (complete when live, food expiry, whole pieces/boxes, Draft only for AI), the
idempotent-create unique index, and append-only logs (GR-10: offer_status_log, offer_edit, offer_edit_change).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

from app.core.migration_ops import drop_append_only, make_append_only

revision = "0005"
down_revision = "0004"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('offer',
    sa.Column('owner_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=True),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('origin', sa.String(length=10), nullable=False),
    sa.Column('ai_source_id', sa.Uuid(), nullable=True),
    sa.Column('item_name', sa.String(length=100), nullable=True),
    sa.Column('category', sa.String(length=30), nullable=True),
    sa.Column('quantity', sa.Numeric(precision=8, scale=2), nullable=True),
    sa.Column('unit', sa.String(length=10), nullable=True),
    sa.Column('expiry_date', sa.Date(), nullable=True),
    sa.Column('availability_start', sa.Date(), nullable=True),
    sa.Column('availability_end', sa.Date(), nullable=True),
    sa.Column('notes', sa.String(length=500), nullable=True),
    sa.Column('pickup_address_text', sa.String(length=200), nullable=True),
    sa.Column('pickup_latitude', sa.Float(), nullable=True),
    sa.Column('pickup_longitude', sa.Float(), nullable=True),
    sa.Column('handling_refrigerated', sa.Boolean(), nullable=True),
    sa.Column('handling_sealed_packaging', sa.Boolean(), nullable=True),
    sa.Column('handling_fits_passenger_car', sa.Boolean(), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.CheckConstraint("category IS NULL OR category IN ('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE','CLOTHING','CLEANING_SUPPLIES','FURNITURE','SCHOOL_SUPPLIES','HYGIENE_PRODUCTS','OTHER')", name=op.f('ck_offer_category')),
    sa.CheckConstraint("origin IN ('MANUAL','AI')", name=op.f('ck_offer_origin')),
    sa.CheckConstraint("status <> 'DRAFT' OR origin = 'AI'", name=op.f('ck_offer_draft_origin')),
    sa.CheckConstraint("status = 'DRAFT' OR (item_name IS NOT NULL AND category IS NOT NULL AND quantity IS NOT NULL AND unit IS NOT NULL AND availability_start IS NOT NULL AND availability_end IS NOT NULL AND pickup_address_text IS NOT NULL AND pickup_latitude IS NOT NULL AND pickup_longitude IS NOT NULL)", name=op.f('ck_offer_complete_when_live')),
    sa.CheckConstraint("status = 'DRAFT' OR category NOT IN ('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE') OR expiry_date IS NOT NULL", name=op.f('ck_offer_expiry_food')),
    sa.CheckConstraint("status IN ('DRAFT','AVAILABLE','MATCHED','COLLECTED','UNDER_REVIEW','COMPLETED','CANCELLED','EXPIRED')", name=op.f('ck_offer_status')),
    sa.CheckConstraint("unit IS NULL OR unit IN ('KG','PIECES','BOXES','LITRES')", name=op.f('ck_offer_unit')),
    sa.CheckConstraint("unit NOT IN ('PIECES','BOXES') OR quantity IS NULL OR quantity = trunc(quantity)", name=op.f('ck_offer_whole_units')),
    sa.CheckConstraint('availability_end IS NULL OR availability_start IS NULL OR availability_end > availability_start', name=op.f('ck_offer_availability_order')),
    sa.CheckConstraint('pickup_latitude IS NULL OR pickup_latitude BETWEEN -90 AND 90', name=op.f('ck_offer_latitude')),
    sa.CheckConstraint('pickup_longitude IS NULL OR pickup_longitude BETWEEN -180 AND 180', name=op.f('ck_offer_longitude')),
    sa.CheckConstraint('quantity IS NULL OR (quantity > 0 AND quantity <= 100000)', name=op.f('ck_offer_quantity_range')),
    sa.ForeignKeyConstraint(['owner_id'], ['account.id'], name=op.f('fk_offer_owner_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer'))
    )
    op.create_index('ix_offer_owner_created', 'offer', ['owner_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_offer_status_end', 'offer', ['status', 'availability_end'], unique=False)
    op.create_index('offer_client_request_uq', 'offer', ['owner_id', 'client_request_id'], unique=True, postgresql_where=sa.text('client_request_id IS NOT NULL'))
    op.create_table('offer_edit',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('kind', sa.String(length=20), nullable=False),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_offer_edit_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_offer_edit_actor_type')),
    sa.CheckConstraint("kind IN ('EDIT','PHOTO_ADDED','PHOTO_REMOVED')", name=op.f('ck_offer_edit_kind')),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_offer_edit_offer_id_offer'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer_edit'))
    )
    op.create_index(op.f('ix_offer_edit_offer_id'), 'offer_edit', ['offer_id'], unique=False)
    op.create_table('offer_photo',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('file_id', sa.Uuid(), nullable=False),
    sa.Column('removed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.ForeignKeyConstraint(['file_id'], ['stored_file.id'], name=op.f('fk_offer_photo_file_id_stored_file'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_offer_photo_offer_id_offer'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer_photo'))
    )
    op.create_index('ix_offer_photo_active', 'offer_photo', ['offer_id'], unique=False, postgresql_where=sa.text('removed_at IS NULL'))
    op.create_table('offer_status_log',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('from_status', sa.String(length=40), nullable=True),
    sa.Column('to_status', sa.String(length=40), nullable=False),
    sa.Column('event', sa.String(length=60), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_offer_status_log_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_offer_status_log_actor_type')),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_offer_status_log_offer_id_offer'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer_status_log'))
    )
    op.create_index(op.f('ix_offer_status_log_offer_id'), 'offer_status_log', ['offer_id'], unique=False)
    op.create_table('offer_window',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('date', sa.Date(), nullable=False),
    sa.Column('start_time', sa.Time(), nullable=False),
    sa.Column('end_time', sa.Time(), nullable=False),
    sa.Column('removed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.CheckConstraint('end_time > start_time', name=op.f('ck_offer_window_order')),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_offer_window_offer_id_offer'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer_window'))
    )
    op.create_index('ix_offer_window_active', 'offer_window', ['offer_id'], unique=False, postgresql_where=sa.text('removed_at IS NULL'))
    op.create_table('offer_edit_change',
    sa.Column('edit_id', sa.Uuid(), nullable=False),
    sa.Column('field_name', sa.String(length=60), nullable=False),
    sa.Column('old_value', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('new_value', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.ForeignKeyConstraint(['edit_id'], ['offer_edit.id'], name=op.f('fk_offer_edit_change_edit_id_offer_edit'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_offer_edit_change'))
    )
    op.create_index(op.f('ix_offer_edit_change_edit_id'), 'offer_edit_change', ['edit_id'], unique=False)

    for table in ("offer_status_log", "offer_edit", "offer_edit_change"):
        make_append_only(table)

def downgrade() -> None:
    for table in ("offer_status_log", "offer_edit", "offer_edit_change"):
        drop_append_only(table)
    op.drop_index(op.f('ix_offer_edit_change_edit_id'), table_name='offer_edit_change')
    op.drop_table('offer_edit_change')
    op.drop_index('ix_offer_window_active', table_name='offer_window', postgresql_where=sa.text('removed_at IS NULL'))
    op.drop_table('offer_window')
    op.drop_index(op.f('ix_offer_status_log_offer_id'), table_name='offer_status_log')
    op.drop_table('offer_status_log')
    op.drop_index('ix_offer_photo_active', table_name='offer_photo', postgresql_where=sa.text('removed_at IS NULL'))
    op.drop_table('offer_photo')
    op.drop_index(op.f('ix_offer_edit_offer_id'), table_name='offer_edit')
    op.drop_table('offer_edit')
    op.drop_index('offer_client_request_uq', table_name='offer', postgresql_where=sa.text('client_request_id IS NOT NULL'))
    op.drop_index('ix_offer_status_end', table_name='offer')
    op.drop_index('ix_offer_owner_created', table_name='offer')
    op.drop_table('offer')
