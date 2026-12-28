from pathlib import Path

import duckdb
import pytest

ROOT = Path(__file__).resolve().parents[1]


@pytest.fixture(scope="session")
def rows():
    """Run a query on the prepared database. Run scripts/run_pipeline.py first."""
    con = duckdb.connect(str(ROOT / "data" / "marketplace.duckdb"), read_only=True)
    yield lambda sql: con.execute(sql).fetchall()
    con.close()
