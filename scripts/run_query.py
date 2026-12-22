"""
Run a SQL file against nq.duckdb and print the result.

Usage:   python scripts/run_query.py sql/q1_london_open.sql
"""
import sys
from pathlib import Path

import duckdb

DB_FILE = "nq.duckdb"

if len(sys.argv) != 2:
    sys.exit("Usage: python scripts/run_query.py sql/your_query.sql")

with duckdb.connect(DB_FILE) as con:
    # Every question uses the full_days view, so create it first.
    con.execute(Path("sql/full_days.sql").read_text())
    result = con.sql(Path(sys.argv[1]).read_text())
    print(result.df().to_string(index=False))
