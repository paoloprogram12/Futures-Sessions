-- Question 2: Do New York's first 30 minutes predict its last 30?
-- First half-hour: yesterday's 4 p.m. close to today's 10 a.m. price.
--   This matches the original study, so it includes the overnight move.
-- Last half-hour: the 3:30 p.m. price to the 4 p.m. close.
-- Measures: how often the two go the same way, and their correlation.

WITH

-- 1. Three prices per full day: 10 a.m., 3:30 p.m., and the 4 p.m. close.
--    The bar stamped 9:59 ends at 10:00, so its close is the 10 a.m. price.
prices AS (
    SELECT
        b.trading_day,
        arg_max(b.close, b.time_utc) FILTER (WHERE strftime(b.time_ny, '%H:%M') <= '09:59') AS at_1000,
        arg_max(b.close, b.time_utc) FILTER (WHERE strftime(b.time_ny, '%H:%M') <= '15:29') AS at_1530,
        arg_max(b.close, b.time_utc) FILTER (WHERE b.regular_hours) AS at_1600
    FROM bars b
    JOIN full_days f USING (trading_day)
    GROUP BY 1
),

-- 2. Each day's two returns. lag() reaches back to the previous day's close.
returns AS (
    SELECT
        trading_day,
        ln(at_1000 / lag(at_1600) OVER (ORDER BY trading_day)) AS first_30,
        ln(at_1600 / at_1530) AS last_30
    FROM prices
)

-- 3. Compare them, before and after 2021.
SELECT
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    count(*) AS num_days,
    round(100 * avg(CASE WHEN sign(first_30) = sign(last_30) THEN 1 ELSE 0 END), 1) AS pct_same_direction,
    round(corr(first_30, last_30), 3) AS correlation,
    round(corr(first_30, last_30) * sqrt(count(*) - 2)
          / sqrt(1 - corr(first_30, last_30) ^ 2), 2) AS t_stat
FROM returns
WHERE first_30 IS NOT NULL AND last_30 IS NOT NULL
GROUP BY 1
ORDER BY 1;
