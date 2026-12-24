"""Read-only access to the lab database, for the notebooks."""
import os
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent


def query(sql):
    """Run one query and return a DataFrame.

    The connection is closed straight away, because DuckDB does not let dbt write
    to the file while another process has it open.
    """
    # Joining an absolute LAB_DB to ROOT leaves it unchanged.
    path = ROOT / os.environ.get("LAB_DB", "lab.duckdb")
    with duckdb.connect(str(path), read_only=True) as connection:
        return connection.sql(sql).df()
