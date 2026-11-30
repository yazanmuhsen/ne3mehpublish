"""itr (2.10): impact_factor (versioned, append-only; KG_PER_MEAL seeded), generated_report

Revision ID: 0011
Revises: 0010
Create Date: 2026-11-30

A-10: only kg per meal is seeded, as a versioned factor taken from platform_settings.kg_per_meal (C-15, brief C1).
D-33: reports store their figures and factors; factors are append-only versions.
"""

from __future__ import annotations

import sqlalchemy as sa
from alembic import op

from app.core.migration_ops import drop_append_only, make_append_only
from sqlalchemy.dialects import postgresql

revision = '0011'
down_revision = '0010'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('impact_factor',
    sa.Column('kind', sa.String(length=30), nullable=False),
    sa.Column('name', sa.String(length=100), nullable=False),
    sa.Column('value', sa.Numeric(precision=12, scale=4), nullable=False),
    sa.Column('unit', sa.String(length=30), nullable=False),
    sa.Column('category', sa.String(length=30), nullable=True),
    sa.Column('source', sa.String(length=300), nullable=False),
    sa.Column('effective_date', sa.Date(), nullable=False),
    sa.Column('created_by', sa.Uuid(), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("(kind = 'KG_PER_MEAL') = (category IS NULL)", name=op.f('ck_impact_factor_category_by_kind')),
    sa.CheckConstraint("kind IN ('KG_PER_MEAL','WASTE_AVOIDED_PER_KG','CO2_AVOIDED_PER_KG','AVG_KG_PER_PIECE','AVG_KG_PER_BOX')", name=op.f('ck_impact_factor_kind')),
    sa.CheckConstraint('char_length(name) BETWEEN 2 AND 100', name=op.f('ck_impact_factor_name_length')),
    sa.CheckConstraint('char_length(source) BETWEEN 1 AND 300', name=op.f('ck_impact_factor_source_length')),
    sa.CheckConstraint('value > 0', name=op.f('ck_impact_factor_value_positive')),
    sa.ForeignKeyConstraint(['created_by'], ['account.id'], name=op.f('fk_impact_factor_created_by_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_impact_factor'))
    )
    op.create_index('impact_factor_version_uq', 'impact_factor', ['kind', sa.literal_column("coalesce(category, '')"), 'effective_date'], unique=True)
    op.create_table('generated_report',
    sa.Column('owner_id', sa.Uuid(), nullable=False),
    sa.Column('client_request_id', sa.Uuid(), nullable=False),
    sa.Column('scope', sa.String(length=15), nullable=False),
    sa.Column('date_from', sa.Date(), nullable=False),
    sa.Column('date_to', sa.Date(), nullable=False),
    sa.Column('format', sa.String(length=5), nullable=False),
    sa.Column('language', sa.String(length=2), nullable=False),
    sa.Column('status', sa.String(length=10), nullable=False),
    sa.Column('attempts', sa.Integer(), nullable=False),
    sa.Column('lease_until', sa.DateTime(timezone=True), nullable=True),
    sa.Column('figures', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('factors_used', postgresql.JSONB(astext_type=sa.Text()), nullable=True),
    sa.Column('file_id', sa.Uuid(), nullable=True),
    sa.Column('last_error', sa.String(length=500), nullable=True),
    sa.Column('finished_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("format IN ('PDF','CSV')", name=op.f('ck_generated_report_format')),
    sa.CheckConstraint("language IN ('AR','EN')", name=op.f('ck_generated_report_language')),
    sa.CheckConstraint("scope IN ('ORGANIZATION','PLATFORM')", name=op.f('ck_generated_report_scope')),
    sa.CheckConstraint("status <> 'READY' OR (file_id IS NOT NULL AND figures IS NOT NULL)", name=op.f('ck_generated_report_ready_has_file')),
    sa.CheckConstraint("status IN ('PENDING','READY','FAILED')", name=op.f('ck_generated_report_status')),
    sa.CheckConstraint('date_to >= date_from', name=op.f('ck_generated_report_period')),
    sa.ForeignKeyConstraint(['file_id'], ['stored_file.id'], name=op.f('fk_generated_report_file_id_stored_file'), ondelete='RESTRICT'),
    sa.ForeignKeyConstraint(['owner_id'], ['account.id'], name=op.f('fk_generated_report_owner_id_account'), ondelete='RESTRICT'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_generated_report'))
    )
    op.create_index('generated_report_client_request_uq', 'generated_report', ['owner_id', 'client_request_id'], unique=True)
    op.create_index('ix_generated_report_owner_created', 'generated_report', ['owner_id', sa.literal_column('created_at DESC')], unique=False)
    op.create_index('ix_generated_report_pending', 'generated_report', ['created_at'], unique=False, postgresql_where=sa.text("status = 'PENDING'"))

    make_append_only('impact_factor')
    # Report files (D-32): CSV joins PDF/JPG/PNG in private storage; uploads are still checked per kind (GR-12).
    op.execute("ALTER TABLE stored_file DROP CONSTRAINT ck_stored_file_ck_stored_file_content_type")
    op.execute("ALTER TABLE stored_file ADD CONSTRAINT ck_stored_file_ck_stored_file_content_type "
               "CHECK (content_type IN ('application/pdf','image/jpeg','image/png','text/csv'))")
    op.execute("""INSERT INTO impact_factor (id, kind, name, value, unit, category, source, effective_date, created_by, created_at)
                  SELECT gen_random_uuid(), 'KG_PER_MEAL', 'Kilograms of food per meal', kg_per_meal, 'kg/meal', NULL,
                         'Part I §6 default (A-10)', DATE '2000-01-01', NULL, now()
                  FROM platform_settings WHERE id = 1""")

def downgrade() -> None:
    drop_append_only('impact_factor')
    op.execute("DELETE FROM stored_file WHERE content_type = 'text/csv'")
    op.execute("ALTER TABLE stored_file DROP CONSTRAINT ck_stored_file_ck_stored_file_content_type")
    op.execute("ALTER TABLE stored_file ADD CONSTRAINT ck_stored_file_ck_stored_file_content_type "
               "CHECK (content_type IN ('application/pdf','image/jpeg','image/png'))")
    op.drop_index('ix_generated_report_pending', table_name='generated_report', postgresql_where=sa.text("status = 'PENDING'"))
    op.drop_index('ix_generated_report_owner_created', table_name='generated_report')
    op.drop_index('generated_report_client_request_uq', table_name='generated_report')
    op.drop_table('generated_report')
    op.drop_index('impact_factor_version_uq', table_name='impact_factor')
    op.drop_table('impact_factor')
