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
    # Create the helper views first: normal trading days, and Fed announcement days.
    for helper in ["sql/full_days.sql", "sql/fomc_dates.sql"]:
        con.execute(Path(helper).read_text())
    result = con.sql(Path(sys.argv[1]).read_text())
    print(result.df().to_string(index=False))
