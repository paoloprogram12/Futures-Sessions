-- Question 5: When price gaps at the open, does it fill the same day?
-- Gap: today's 9:30 a.m. open vs yesterday's 4 p.m. close.
--   NQ trades overnight, so the "gap" is the overnight move.
-- Fill: price touches yesterday's close between 9:30 a.m. and 4 p.m.
-- Baseline: how often price moves the same distance the OTHER way.
--   If gaps don't tend to fill, both should happen about equally often.
-- Smallest gap that counts: 0.1% of yesterday's close.

WITH

-- 1. Regular-hours bars on full days.
rth AS (
    SELECT b.trading_day, b.time_utc, b.open, b.high, b.low, b.close
    FROM bars b
    JOIN full_days f USING (trading_day)
    WHERE b.regular_hours
),

-- 2. Each day's open, close, high and low.
daily AS (
    SELECT
        trading_day,
        arg_min(open, time_utc) AS day_open,
        arg_max(close, time_utc) AS day_close,
        max(high) AS day_high,
        min(low) AS day_low
    FROM rth
    GROUP BY 1
),

-- 3. The gap: today's open vs yesterday's close.
gaps AS (
    SELECT
        *,
        lag(day_close) OVER (ORDER BY trading_day) AS prev_close
    FROM daily
),

-- 4. Did price go back to yesterday's close (fill)?
--    Did it go the same distance the other way (baseline)?
outcomes AS (
    SELECT
        trading_day,
        CASE WHEN day_open > prev_close THEN 'up' ELSE 'down' END AS gap_direction,
        abs(day_open / prev_close - 1) * 100 AS gap_pct,
        CASE WHEN day_open > prev_close THEN day_low <= prev_close
             ELSE day_high >= prev_close END AS filled,
        CASE WHEN day_open > prev_close THEN day_high >= day_open + (day_open - prev_close)
             ELSE day_low <= day_open - (prev_close - day_open) END AS went_other_way
    FROM gaps
    WHERE prev_close IS NOT NULL
      AND abs(day_open / prev_close - 1) >= 0.001
),

-- 5. Group gaps by size.
sized AS (
    SELECT
        *,
        CASE
            WHEN gap_pct < 0.25 THEN '1. 0.10-0.25%'
            WHEN gap_pct < 0.5  THEN '2. 0.25-0.50%'
            WHEN gap_pct < 1.0  THEN '3. 0.50-1.00%'
            ELSE                     '4. over 1.00%'
        END AS gap_size
    FROM outcomes
)

SELECT
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    gap_size,
    count(*) AS num_days,
    round(100 * avg(filled::INT), 1) AS pct_filled,
    round(100 * avg(went_other_way::INT), 1) AS pct_same_distance_other_way,
    round(100 * avg(filled::INT) - 100 * avg(went_other_way::INT), 1) AS edge_pct_points,
    round(avg(filled::INT - went_other_way::INT)
          / (stddev(filled::INT - went_other_way::INT) / sqrt(count(*))), 2) AS t_stat
FROM sized
GROUP BY 1, 2
ORDER BY 1, 2;
