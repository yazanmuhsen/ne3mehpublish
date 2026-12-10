"""dcm (2.2): same-day offers allowed (availability end on or after start)

Revision ID: 0017
Revises: 0016
Create Date: 2026-12-10

Q-20 (team decision 2026-12-10): FR-DCM-02 (02.5) "end after start" is read as end on or after start,
so an offer can be available for a single day (cooked or perishable food).
"""

from __future__ import annotations

from alembic import op

revision = '0017'
down_revision = '0016'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.drop_constraint(op.f('ck_offer_availability_order'), 'offer', type_='check')
    op.create_check_constraint(op.f('ck_offer_availability_order'), 'offer',
                               'availability_end IS NULL OR availability_start IS NULL OR availability_end >= availability_start')


def downgrade() -> None:
    op.drop_constraint(op.f('ck_offer_availability_order'), 'offer', type_='check')
    op.create_check_constraint(op.f('ck_offer_availability_order'), 'offer',
                               'availability_end IS NULL OR availability_start IS NULL OR availability_end > availability_start')
