# Futures Sessions

Which popular beliefs about futures trading sessions are true, and which stopped working after 2021?

This project tests five beliefs on Nasdaq futures (NQ), using one-minute prices from 2010 to now. It's research, not a trading strategy.

## The questions

1. Does price still rise around the London open?
2. Do New York's first 30 minutes predict its last 30?
3. When price breaks the opening range, does it keep going?
4. If New York opens in the lower half of London's range, does it hit London's low first?
5. When price gaps at the open, does it fill the same day?

## Setup

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

## Load the data

Unzip the Databento files (NQ, `ohlcv-1m`) into `data/`, then run this from the project folder:

```bash
python scripts/load_data.py data
```

This creates `nq.duckdb`, a database with one table called `bars`.

Raw prices aren't included in this repo.

## Run a question

Each question is a SQL file in `sql/`. To run one:

```bash
python scripts/run_query.py sql/q1_london_open.sql
```

## Browse the data

DuckDB has a built-in viewer that opens in your browser. From the project folder:

```bash
source .venv/bin/activate
python -c "import duckdb; con = duckdb.connect('nq.duckdb'); con.sql('CALL start_ui()'); input('Viewer running. Press Enter to stop.')"
```

It opens at `localhost:4213`. The first time, it needs internet to download the viewer. Press Enter in the terminal to close it.

In the viewer:

1. Click **Notebooks**, then **+** to start a new notebook.
2. In the top right of a cell, change the dropdown from **memory** to **nq**, so the cell can see the `bars` table.
3. Paste a query and click **▷** to run it.
4. Click any column under `bars` in the bottom left for quick stats.

Starter queries:

```sql
-- The last 50 minutes
SELECT time_ny, session, symbol, open, high, low, close, volume
FROM bars
ORDER BY time_utc DESC
LIMIT 50;

-- One full day
SELECT time_ny, session, open, high, low, close, volume
FROM bars
WHERE trading_day = '2026-12-18'
ORDER BY time_utc;

-- The big one-minute jumps the loader flagged
SELECT time_ny, symbol, open, close
FROM bars
WHERE big_jump;

-- Highest and lowest price each year
SELECT year(trading_day) AS year, min(low) AS lowest, max(high) AS highest
FROM bars
GROUP BY 1
ORDER BY 1;
```

## Folders

- `data/`: raw price files, kept off GitHub
- `scripts/`: Python for loading and testing
- `sql/`: one query file per question
