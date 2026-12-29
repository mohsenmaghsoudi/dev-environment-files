"""Baseline created by the PostgreSQL initialization script."""

from alembic import op

revision = "001"
down_revision = None


def upgrade():
    op.execute(
        "CREATE TABLE IF NOT EXISTS inventory (id integer PRIMARY KEY CHECK(id > 0), name text NOT NULL CHECK(btrim(name) <> ''), quantity integer NOT NULL CHECK(quantity >= 0))"
    )


def downgrade():
    raise RuntimeError("The initial schema belongs to the lab container.")
