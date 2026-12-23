-- Question 6: Do all the gains happen overnight?
-- Overnight: yesterday's 4 p.m. close to today's 9:30 a.m. open.
--   NQ trades about 16.5 of those hours (it pauses 5 to 6 p.m.).
-- Daytime: today's 9:30 a.m. open to the 4 p.m. close, 6.5 hours.
-- Baseline: gain per trading hour. If overnight wins only because it's
-- longer, the per-hour numbers should be about the same.

WITH

-- 1. Each full day's 9:30 open and 4 p.m. close.
daily AS (
    SELECT
        b.trading_day,
        arg_min(b.open, b.time_utc) AS day_open,
        arg_max(b.close, b.time_utc) AS day_close
    FROM bars b
    JOIN full_days f USING (trading_day)
    WHERE b.regular_hours
    GROUP BY 1
),

-- 2. Split each day into its overnight and daytime moves.
parts AS (
    SELECT
        trading_day,
        ln(day_open / lag(day_close) OVER (ORDER BY trading_day)) AS overnight,
        ln(day_close / day_open) AS daytime
    FROM daily
)

-- 3. Add them up, and compare per day and per hour.
SELECT
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    count(*) AS num_days,
    round(100 * sum(overnight), 1) AS total_overnight_pct,
    round(100 * sum(daytime), 1) AS total_daytime_pct,
    round(100 * sum(overnight) / (sum(overnight) + sum(daytime)), 0) AS pct_of_gain_overnight,
    round(10000 * avg(overnight) / 16.5, 2) AS overnight_bp_per_hour,
    round(10000 * avg(daytime) / 6.5, 2) AS daytime_bp_per_hour,
    round(avg(overnight) / (stddev(overnight) / sqrt(count(*))), 2) AS t_overnight,
    round(avg(daytime) / (stddev(daytime) / sqrt(count(*))), 2) AS t_daytime
FROM parts
WHERE overnight IS NOT NULL
GROUP BY 1
ORDER BY 1;
