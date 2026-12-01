"""ora (2.14): placement

Revision ID: 0013
Revises: 0012
Create Date: 2026-12-01

D-31: Featured and Sponsored are one Placement, at most `max_active_placements` per day (checked under the
platform_settings lock, SD §6.5); removal is soft (GR-11). Rankings are computed at read time (no table).
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision = '0013'
down_revision = '0012'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('placement',
    sa.Column('organization_id', sa.Uuid(), nullable=False),
    sa.Column('label', sa.String(length=10), nullable=False),
    sa.Column('start_date', sa.Date(), nullable=False),
    sa.Column('end_date', sa.Date(), nullable=False),
    sa.Column('version', sa.Integer(), nullable=False),
    sa.Column('created_by', sa.Uuid(), nullable=False),
    sa.Column('removed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('removed_by', sa.Uuid(), nullable=True),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("label IN ('FEATURED','SPONSORED')", name=op.f('ck_placement_label')),
    sa.CheckConstraint('end_date >= start_date', name=op.f('ck_placement_date_order')),
    sa.CheckConstraint('(removed_at IS NULL) = (removed_by IS NULL)', name=op.f('ck_placement_removed_pair')),
    sa.ForeignKeyConstraint(['organization_id'], ['account.id'], name=op.f('fk_placement_organization_id_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['created_by'], ['account.id'], name=op.f('fk_placement_created_by_account'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['removed_by'], ['account.id'], name=op.f('fk_placement_removed_by_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_placement'))
    )
    op.create_index('ix_placement_dates', 'placement', ['start_date', 'end_date'], unique=False)
    op.create_index(op.f('ix_placement_organization_id'), 'placement', ['organization_id'], unique=False)


def downgrade() -> None:
    op.drop_index(op.f('ix_placement_organization_id'), table_name='placement')
    op.drop_index('ix_placement_dates', table_name='placement')
    op.drop_table('placement')
