"""Helpers used by Alembic migrations."""

from __future__ import annotations

from alembic import op

FORBID_UPDATE_DELETE_FN = """
CREATE OR REPLACE FUNCTION forbid_update_delete() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'table % is append-only: % is not allowed', TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'insufficient_privilege';
END
$$;
"""


def create_forbid_function() -> None:
    op.execute(FORBID_UPDATE_DELETE_FN)


def make_append_only(table: str) -> None:
    """GR-10 / NFR-DATA-03: rows of `table` can be inserted and read, never changed or removed."""
    op.execute(
        f"CREATE TRIGGER {table}_no_update_delete BEFORE UPDATE OR DELETE ON {table} "
        "FOR EACH ROW EXECUTE FUNCTION forbid_update_delete();"
    )
    op.execute(
        f"CREATE TRIGGER {table}_no_truncate BEFORE TRUNCATE ON {table} "
        "FOR EACH STATEMENT EXECUTE FUNCTION forbid_update_delete();"
    )


def drop_append_only(table: str) -> None:
    op.execute(f"DROP TRIGGER IF EXISTS {table}_no_update_delete ON {table};")
    op.execute(f"DROP TRIGGER IF EXISTS {table}_no_truncate ON {table};")
