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

Put the Databento CSV (NQ, `ohlcv-1m`) in `data/`, then run this from the project folder:

```bash
python scripts/load_data.py data/your_file.csv
```

This creates `nq.duckdb`, a database with one table called `bars`.

Raw prices aren't included in this repo.

## Folders

- `data/`: raw price files, kept off GitHub
- `scripts/`: Python for loading and testing
- `sql/`: one query file per question
