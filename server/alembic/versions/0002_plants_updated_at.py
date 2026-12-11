"""Схема v2: у растений появляется updated_at с заполнением старых строк.

Revision ID: 0002
Revises: 0001
Create Date: 2026-03-02
"""
from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("plants", sa.Column("updated_at", sa.DateTime(), nullable=True))
    # Старые строки получают время создания: данные не теряются.
    op.execute("UPDATE plants SET updated_at = created_at WHERE updated_at IS NULL")
    with op.batch_alter_table("plants") as batch:
        batch.alter_column("updated_at", existing_type=sa.DateTime(), nullable=False)


def downgrade() -> None:
    with op.batch_alter_table("plants") as batch:
        batch.drop_column("updated_at")
