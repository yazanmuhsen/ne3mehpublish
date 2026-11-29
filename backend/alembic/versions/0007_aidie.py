"""aidie (2.3): ai_extraction, draft_item, draft_field_hint; offer.ai_source_id -> ai_extraction

Revision ID: 0007
Revises: 0006
Create Date: 2026-11-29

SD §6: the extraction job row (verbatim description, attempts, lease), each Draft's position and its
field hints. A Draft is an offer row (2.2); its children go with it (GR-11 allows deleting Drafts).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision = "0007"
down_revision = "0006"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('ai_extraction',
    sa.Column('owner_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('description_text', sa.Text(), nullable=False),
    sa.Column('status', sa.String(length=20), nullable=False),
    sa.Column('failure_code', sa.String(length=30), nullable=True),
    sa.Column('attempts', sa.Integer(), nullable=False),
    sa.Column('more_items_found', sa.Boolean(), server_default=sa.text('false'), nullable=False),
    sa.Column('processing_started_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('worker_lease_until', sa.DateTime(timezone=True), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('PROCESSING','COMPLETED','NO_ITEMS','FAILED')", name=op.f('ck_ai_extraction_status')),
    sa.CheckConstraint("(status = 'FAILED') = (failure_code IS NOT NULL)", name=op.f('ck_ai_extraction_failure_only_when_failed')),
    sa.CheckConstraint("failure_code IS NULL OR failure_code IN ('AI_UNAVAILABLE','AI_TIMEOUT','AI_RESPONSE_INVALID','SAVE_FAILED','INTERRUPTED')", name=op.f('ck_ai_extraction_failure_code')),
    sa.CheckConstraint('char_length(description_text) BETWEEN 1 AND 1000', name=op.f('ck_ai_extraction_description_length')),
    sa.CheckConstraint('attempts >= 1', name=op.f('ck_ai_extraction_attempts')),
    sa.ForeignKeyConstraint(['owner_id'], ['account.id'], name=op.f('fk_ai_extraction_owner_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_ai_extraction'))
    )
    op.create_index('ai_extraction_client_request_uq', 'ai_extraction', ['owner_id', 'client_request_id'], unique=True)
    op.create_index('ix_ai_extraction_owner_created', 'ai_extraction', ['owner_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_ai_extraction_processing', 'ai_extraction', ['status', 'processing_started_at'], unique=False, postgresql_where=sa.text("status = 'PROCESSING'"))
    op.create_table('draft_item',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('extraction_id', sa.Uuid(), nullable=False),
    sa.Column('position', sa.Integer(), nullable=False),
    sa.CheckConstraint('position BETWEEN 1 AND 10', name=op.f('ck_draft_item_position')),
    sa.ForeignKeyConstraint(['extraction_id'], ['ai_extraction.id'], name=op.f('fk_draft_item_extraction_id_ai_extraction'), ondelete='CASCADE'),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_draft_item_offer_id_offer'), ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('offer_id', name=op.f('pk_draft_item')),
    sa.UniqueConstraint('extraction_id', 'position', name='draft_item_position_uq')
    )
    op.create_index(op.f('ix_draft_item_extraction_id'), 'draft_item', ['extraction_id'], unique=False)
    op.create_table('draft_field_hint',
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('field', sa.String(length=20), nullable=False),
    sa.Column('hint', sa.String(length=20), nullable=False),
    sa.CheckConstraint("field IN ('item_name','quantity','unit','category','expiry_date','notes')", name=op.f('ck_draft_field_hint_field')),
    sa.CheckConstraint("hint IN ('AI_FILLED','AMBIGUOUS','NOT_STATED')", name=op.f('ck_draft_field_hint_hint')),
    sa.ForeignKeyConstraint(['offer_id'], ['offer.id'], name=op.f('fk_draft_field_hint_offer_id_offer'), ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('offer_id', 'field', name=op.f('pk_draft_field_hint'))
    )
    op.create_foreign_key(op.f('fk_offer_ai_source_id_ai_extraction'), 'offer', 'ai_extraction', ['ai_source_id'], ['id'], ondelete='RESTRICT')


def downgrade() -> None:
    op.drop_constraint(op.f('fk_offer_ai_source_id_ai_extraction'), 'offer', type_='foreignkey')
    op.drop_table('draft_field_hint')
    op.drop_index(op.f('ix_draft_item_extraction_id'), table_name='draft_item')
    op.drop_table('draft_item')
    op.drop_index('ix_ai_extraction_processing', table_name='ai_extraction', postgresql_where=sa.text("status = 'PROCESSING'"))
    op.drop_index('ix_ai_extraction_owner_created', table_name='ai_extraction')
    op.drop_index('ai_extraction_client_request_uq', table_name='ai_extraction')
    op.drop_table('ai_extraction')
