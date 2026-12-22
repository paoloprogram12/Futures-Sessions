"""
Load NQ one-minute prices from Databento into a SQL database.

Usage:   python scripts/load_data.py data
         (a folder of Databento CSV files, or a single file)
Result:  nq.duckdb, a database with one table called "bars"
"""
import sys
from pathlib import Path

import duckdb
import pandas as pd

DB_FILE = "nq.duckdb"
BIG_JUMP = 0.02  # flag any one-minute move larger than 2%


# STEP 1: COLLECT. Read every file and stack them into one table.
def read_files(path):
    path = Path(path)
    if path.is_dir():
        files = sorted(path.rglob("*.csv")) + sorted(path.rglob("*.csv.zst"))
    else:
        files = [path]
    if not files:
        sys.exit(f"No CSV files found in {path}")
    print(f"Reading {len(files)} file(s)...")

    df = pd.concat((pd.read_csv(f) for f in files), ignore_index=True)

    needed = ["ts_event", "instrument_id", "open", "high", "low", "close", "volume"]
    missing = [c for c in needed if c not in df.columns]
    if missing:
        sys.exit(f"These files are missing columns: {missing}")

    # Databento can save times as text or as a huge number (nanoseconds).
    df["time_utc"] = pd.to_datetime(df["ts_event"], utc=True)

    # It can also save prices as whole numbers: 20000.25 -> 20000250000000.
    prices = ["open", "high", "low", "close"]
    if df["close"].median() > 1_000_000:
        df[prices] = df[prices] / 1_000_000_000

    if "symbol" not in df.columns:
        df["symbol"] = df["instrument_id"].astype(str)

    return df


# STEP 2: CLEAN. Keep one contract per day, then label each minute.
def keep_main_contract(df):
    # Spreads trade two months against each other, like "NQH6-NQM6".
    # Their prices are differences, not index levels, so they go.
    spreads = df["symbol"].astype(str).str.contains("-")
    print(f"Dropped {spreads.sum():,} spread rows")
    df = df[~spreads].copy()

    df = add_trading_day(df)

    # Several contract months trade at once. Keep whichever one
    # traded the most that day, which is the one traders actually use.
    volume = df.groupby(["trading_day", "instrument_id"])["volume"].sum()
    main = volume.groupby(level="trading_day").idxmax().tolist()
    keep = df.set_index(["trading_day", "instrument_id"]).index.isin(main)
    print(f"Dropped {(~keep).sum():,} rows from less-traded contracts")

    return df[keep].sort_values("time_utc").reset_index(drop=True)


def add_trading_day(df):
    # New York time. This handles daylight saving for us.
    ny = df["time_utc"].dt.tz_convert("America/New_York")
    df["time_ny"] = ny.dt.tz_localize(None)
    # The futures day starts at 6 p.m. the evening before.
    # Adding 6 hours turns Sunday 6 p.m. into Monday.
    df["trading_day"] = (df["time_ny"] + pd.Timedelta(hours=6)).dt.date
    return df


def add_labels(df):
    def session(hour):
        if hour >= 20 or hour < 2:
            return "Asia"
        if hour < 8:
            return "London"
        if hour < 16:
            return "New York"
        return "Other"

    df["session"] = df["time_ny"].dt.hour.map(session)

    minute_of_day = df["time_ny"].dt.hour * 60 + df["time_ny"].dt.minute
    df["regular_hours"] = minute_of_day.between(9 * 60 + 30, 16 * 60 - 1)
    return df


# STEP 3: INSPECT. Flag problems. Nothing gets deleted here.
def add_flags(df):
    top = df[["open", "close"]].max(axis=1)
    bottom = df[["open", "close"]].min(axis=1)
    df["bad_bar"] = (df["high"] < top) | (df["low"] > bottom)

    df["duplicate"] = df.duplicated("time_utc")

    same_day = df["trading_day"] == df["trading_day"].shift()
    minutes = df["time_utc"].diff().dt.total_seconds() / 60
    df["minutes_missing"] = (minutes - 1).where(same_day, 0).clip(lower=0).astype(int)

    previous_id = df["instrument_id"].shift()
    df["new_contract"] = previous_id.notna() & (df["instrument_id"] != previous_id)

    move = (df["open"] / df["close"].shift() - 1).abs()
    df["big_jump"] = (move > BIG_JUMP) & ~df["new_contract"]
    return df


# STEP 4: ORGANIZE. Save everything as a SQL table.
def save(df):
    bars = df[[
        "time_utc", "time_ny", "trading_day", "session", "regular_hours",
        "symbol", "instrument_id", "open", "high", "low", "close", "volume",
        "bad_bar", "duplicate", "minutes_missing", "new_contract", "big_jump",
    ]]
    with duckdb.connect(DB_FILE) as con:
        con.register("bars_df", bars)
        con.execute("CREATE OR REPLACE TABLE bars AS SELECT * FROM bars_df")


def report(df):
    print(f"\nRows kept:         {len(df):,}")
    print(f"Dates (New York):  {df['time_ny'].min()} to {df['time_ny'].max()}")
    print(f"Trading days:      {df['trading_day'].nunique():,}")
    print(f"Price range:       {df['low'].min():,.2f} to {df['high'].max():,.2f}")
    print("\nMinutes per session:")
    print(df["session"].value_counts().to_string())
    print("\nThings to check:")
    print(f"  Impossible bars:   {df['bad_bar'].sum()}")
    print(f"  Duplicate minutes: {df['duplicate'].sum()}")
    print(f"  Missing minutes:   {df['minutes_missing'].sum():,}")
    print(f"  Contract changes:  {df['new_contract'].sum()}")
    print(f"  Big jumps:         {df['big_jump'].sum()}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: python scripts/load_data.py data")
    data = read_files(sys.argv[1])
    data = add_flags(add_labels(keep_main_contract(data)))
    save(data)
    report(data)
    print(f"\nSaved to {DB_FILE}")
