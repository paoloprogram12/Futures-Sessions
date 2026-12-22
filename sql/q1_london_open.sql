-- Question 1: Does price still rise around the London open?
-- Measure: the average return of each hour of the trading day (New York time),
-- before and after 2021. The London open is the 2 a.m. hour (2:00 to 2:59).

WITH

-- 1. The last price of every hour, on full days only.
hour_close AS (
    SELECT
        b.trading_day,
        hour(b.time_ny) AS hour_ny,
        arg_max(b.close, b.time_utc) AS close
    FROM bars b
    JOIN full_days f USING (trading_day)
    GROUP BY 1, 2
),

-- 2. Put the hours in trading order: the day starts at 6 p.m.,
--    so 6 p.m. is first and 4 p.m. is last.
ordered AS (
    SELECT *, (hour_ny + 6) % 24 AS position
    FROM hour_close
),

-- 3. Each hour's return: this hour's last price vs the previous hour's.
--    The first hour (6 p.m.) has nothing before it that day, so it's skipped.
hour_return AS (
    SELECT
        trading_day,
        hour_ny,
        position,
        ln(close / lag(close) OVER (PARTITION BY trading_day ORDER BY position)) AS log_return
    FROM ordered
)

-- 4. Average each hour, split into two periods.
SELECT
    hour_ny,
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    count(*) AS num_days,
    round(avg(log_return) * 252 * 100, 2) AS yearly_pct,
    round(avg(log_return) / (stddev(log_return) / sqrt(count(*))), 2) AS t_stat
FROM hour_return
WHERE log_return IS NOT NULL
GROUP BY 1, 2
ORDER BY 2, min(position);
