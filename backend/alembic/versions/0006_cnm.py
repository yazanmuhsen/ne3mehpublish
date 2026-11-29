"""cnm (2.4): request, request_window, request_match_entry, request_status_log, request_edit, request_edit_change

Revision ID: 0006
Revises: 0005
Create Date: 2026-11-29

SD §6: request checks (matched range, whole pieces/boxes, HIGH needs needed_by, open_until on or
before needed_by), the idempotent-create unique index, the ledger (one entry per match id), a
deferred constraint trigger keeping request.matched_quantity equal to the sum of counted quantities
of CONFIRMED + COMPLETED entries, and append-only logs (GR-10).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

from app.core.migration_ops import drop_append_only, make_append_only

revision = "0006"
down_revision = "0005"
branch_labels = None
depends_on = None

_CATEGORIES = "('COOKED_FOOD','PACKAGED_FOOD','FRESH_PRODUCE','CLOTHING','CLEANING_SUPPLIES','FURNITURE','SCHOOL_SUPPLIES','HYGIENE_PRODUCTS','OTHER')"
_UNITS = "('KG','PIECES','BOXES','LITRES')"

LEDGER_CHECK_FN = """
CREATE OR REPLACE FUNCTION request_ledger_check() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    rid uuid;
    stored numeric;
    total numeric;
BEGIN
    IF TG_TABLE_NAME = 'request' THEN rid := NEW.id; ELSE rid := NEW.request_id; END IF;
    SELECT matched_quantity INTO stored FROM request WHERE id = rid;
    SELECT COALESCE(SUM(counted_quantity), 0) INTO total FROM request_match_entry
        WHERE request_id = rid AND state IN ('CONFIRMED', 'COMPLETED');
    IF stored IS DISTINCT FROM total THEN
        RAISE EXCEPTION 'request %: matched_quantity % differs from the ledger sum %', rid, stored, total
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END
$$;
"""


def upgrade() -> None:
    op.create_table('request',
    sa.Column('owner_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=True),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('item_name', sa.String(length=100), nullable=True),
    sa.Column('category', sa.String(length=30), nullable=False),
    sa.Column('quantity', sa.Numeric(precision=8, scale=2), nullable=False),
    sa.Column('unit', sa.String(length=10), nullable=False),
    sa.Column('matched_quantity', sa.Numeric(precision=8, scale=2), server_default=sa.text('0'), nullable=False),
    sa.Column('urgency', sa.String(length=10), nullable=False),
    sa.Column('needed_by', sa.Date(), nullable=True),
    sa.Column('open_until', sa.Date(), nullable=False),
    sa.Column('notes', sa.String(length=500), nullable=True),
    sa.Column('address_text', sa.String(length=200), nullable=False),
    sa.Column('latitude', sa.Float(), nullable=False),
    sa.Column('longitude', sa.Float(), nullable=False),
    sa.Column('req_refrigerated', sa.Boolean(), server_default=sa.text('false'), nullable=False),
    sa.Column('req_sealed_packaging', sa.Boolean(), server_default=sa.text('false'), nullable=False),
    sa.Column('req_fits_passenger_car', sa.Boolean(), server_default=sa.text('false'), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.CheckConstraint("status IN ('OPEN','MATCHED','FULFILLED','CLOSED','EXPIRED')", name=op.f('ck_request_status')),
    sa.CheckConstraint(f"category IN {_CATEGORIES}", name=op.f('ck_request_category')),
    sa.CheckConstraint(f"unit IN {_UNITS}", name=op.f('ck_request_unit')),
    sa.CheckConstraint("urgency IN ('LOW','MEDIUM','HIGH')", name=op.f('ck_request_urgency')),
    sa.CheckConstraint('quantity > 0 AND quantity <= 100000', name=op.f('ck_request_quantity_range')),
    sa.CheckConstraint('matched_quantity >= 0 AND matched_quantity <= quantity', name=op.f('ck_request_matched_range')),
    sa.CheckConstraint("unit NOT IN ('PIECES','BOXES') OR quantity = trunc(quantity)", name=op.f('ck_request_whole_units')),
    sa.CheckConstraint("urgency <> 'HIGH' OR needed_by IS NOT NULL", name=op.f('ck_request_high_needs_date')),
    sa.CheckConstraint('needed_by IS NULL OR open_until <= needed_by', name=op.f('ck_request_open_until_order')),
    sa.CheckConstraint('latitude BETWEEN -90 AND 90', name=op.f('ck_request_latitude')),
    sa.CheckConstraint('longitude BETWEEN -180 AND 180', name=op.f('ck_request_longitude')),
    sa.ForeignKeyConstraint(['owner_id'], ['account.id'], name=op.f('fk_request_owner_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request'))
    )
    op.create_index('ix_request_owner_created', 'request', ['owner_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_request_status_open_until', 'request', ['status', 'open_until'], unique=False)
    op.create_index('request_client_request_uq', 'request', ['owner_id', 'client_request_id'], unique=True, postgresql_where=sa.text('client_request_id IS NOT NULL'))

    op.create_table('request_window',
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('date', sa.Date(), nullable=False),
    sa.Column('start_time', sa.Time(), nullable=False),
    sa.Column('end_time', sa.Time(), nullable=False),
    sa.Column('removed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.CheckConstraint('end_time > start_time', name=op.f('ck_request_window_order')),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_request_window_request_id_request'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request_window'))
    )
    op.create_index('ix_request_window_active', 'request_window', ['request_id'], unique=False, postgresql_where=sa.text('removed_at IS NULL'))

    op.create_table('request_match_entry',
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('match_id', sa.Uuid(), nullable=False),
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('offer_quantity', sa.Numeric(precision=8, scale=2), nullable=False),
    sa.Column('offer_unit', sa.String(length=10), nullable=False),
    sa.Column('counted_quantity', sa.Numeric(precision=8, scale=2), nullable=False),
    sa.Column('state', sa.String(length=20), nullable=False),
    sa.Column('released_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('completed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("state IN ('CONFIRMED','COMPLETED','RELEASED')", name=op.f('ck_request_match_entry_state')),
    sa.CheckConstraint('counted_quantity >= 0', name=op.f('ck_request_match_entry_counted')),
    sa.CheckConstraint('offer_quantity > 0', name=op.f('ck_request_match_entry_offer_quantity')),
    sa.CheckConstraint(f"offer_unit IN {_UNITS}", name=op.f('ck_request_match_entry_offer_unit')),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_request_match_entry_request_id_request'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_request_match_entry_offer_id_offer'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request_match_entry'))
    )
    op.create_index(op.f('ix_request_match_entry_request_id'), 'request_match_entry', ['request_id'], unique=False)
    op.create_index('request_match_entry_match_uq', 'request_match_entry', ['match_id'], unique=True)

    op.create_table('request_status_log',
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('from_status', sa.String(length=40), nullable=True),
    sa.Column('to_status', sa.String(length=40), nullable=False),
    sa.Column('event', sa.String(length=60), nullable=False),
    sa.Column('reason', sa.String(length=500), nullable=True),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_request_status_log_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_request_status_log_actor_type')),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_request_status_log_request_id_request'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request_status_log'))
    )
    op.create_index(op.f('ix_request_status_log_request_id'), 'request_status_log', ['request_id'], unique=False)

    op.create_table('request_edit',
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('actor_type', sa.String(length=20), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(actor_type = 'SYSTEM') = (actor_id IS NULL)", name=op.f('ck_request_edit_actor')),
    sa.CheckConstraint("actor_type IN ('ADMIN','ORGANIZATION','SYSTEM')", name=op.f('ck_request_edit_actor_type')),
    sa.ForeignKeyConstraint(['request_id'], ['request.id'], name=op.f('fk_request_edit_request_id_request'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request_edit'))
    )
    op.create_index(op.f('ix_request_edit_request_id'), 'request_edit', ['request_id'], unique=False)

    op.create_table('request_edit_change',
    sa.Column('edit_id', sa.Uuid(), nullable=False),
    sa.Column('field_name', sa.String(length=60), nullable=False),
    sa.Column('old_value', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('new_value', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.ForeignKeyConstraint(['edit_id'], ['request_edit.id'], name=op.f('fk_request_edit_change_edit_id_request_edit'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_request_edit_change'))
    )
    op.create_index(op.f('ix_request_edit_change_edit_id'), 'request_edit_change', ['edit_id'], unique=False)

    for table in ("request_status_log", "request_edit", "request_edit_change"):
        make_append_only(table)

    op.execute(LEDGER_CHECK_FN)
    op.execute("CREATE CONSTRAINT TRIGGER request_ledger_sum AFTER INSERT OR UPDATE OF matched_quantity ON request "
               "DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION request_ledger_check();")
    op.execute("CREATE CONSTRAINT TRIGGER request_match_entry_ledger_sum AFTER INSERT OR UPDATE ON request_match_entry "
               "DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION request_ledger_check();")


def downgrade() -> None:
    op.execute("DROP TRIGGER IF EXISTS request_match_entry_ledger_sum ON request_match_entry;")
    op.execute("DROP TRIGGER IF EXISTS request_ledger_sum ON request;")
    op.execute("DROP FUNCTION IF EXISTS request_ledger_check();")
    for table in ("request_status_log", "request_edit", "request_edit_change"):
        drop_append_only(table)
    op.drop_index(op.f('ix_request_edit_change_edit_id'), table_name='request_edit_change')
    op.drop_table('request_edit_change')
    op.drop_index(op.f('ix_request_edit_request_id'), table_name='request_edit')
    op.drop_table('request_edit')
    op.drop_index(op.f('ix_request_status_log_request_id'), table_name='request_status_log')
    op.drop_table('request_status_log')
    op.drop_index('request_match_entry_match_uq', table_name='request_match_entry')
    op.drop_index(op.f('ix_request_match_entry_request_id'), table_name='request_match_entry')
    op.drop_table('request_match_entry')
    op.drop_index('ix_request_window_active', table_name='request_window', postgresql_where=sa.text('removed_at IS NULL'))
    op.drop_table('request_window')
    op.drop_index('request_client_request_uq', table_name='request', postgresql_where=sa.text('client_request_id IS NOT NULL'))
    op.drop_index('ix_request_status_open_until', table_name='request')
    op.drop_index('ix_request_owner_created', table_name='request')
    op.drop_table('request')
