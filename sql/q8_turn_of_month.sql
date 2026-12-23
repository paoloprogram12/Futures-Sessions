-- Question 8: Does the market rise more around the turn of the month?
-- Turn of the month: the last trading day of a month and the first three
-- trading days of the next (Lakonishok and Smidt, 1988).
-- Daily return: 4 p.m. close to the next 4 p.m. close.
-- Baseline: the average daily return on all other days.

WITH

-- 1. Each full day's 4 p.m. close.
daily AS (
    SELECT b.trading_day, arg_max(b.close, b.time_utc) AS day_close
    FROM bars b
    JOIN full_days f USING (trading_day)
    WHERE b.regular_hours
    GROUP BY 1
),

-- 2. Daily returns, and each day's position in its month.
numbered AS (
    SELECT
        trading_day,
        ln(day_close / lag(day_close) OVER (ORDER BY trading_day)) AS ret,
        row_number() OVER (PARTITION BY date_trunc('month', trading_day) ORDER BY trading_day) AS day_from_start,
        row_number() OVER (PARTITION BY date_trunc('month', trading_day) ORDER BY trading_day DESC) AS day_from_end
    FROM daily
),

-- 3. Label turn-of-month days.
labeled AS (
    SELECT
        *,
        CASE WHEN day_from_end = 1 OR day_from_start <= 3 THEN 'Turn of month' ELSE 'Other days' END AS window_type
    FROM numbered
    WHERE ret IS NOT NULL
),

-- 4. Average each group, before and after 2021.
stats AS (
    SELECT
        CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
        window_type,
        count(*) AS n,
        avg(ret) AS mean_ret,
        var_samp(ret) AS var_ret
    FROM labeled
    GROUP BY 1, 2
)

SELECT
    t.period,
    t.n AS turn_days,
    o.n AS other_days,
    round(10000 * t.mean_ret, 2) AS turn_bp_per_day,
    round(10000 * o.mean_ret, 2) AS other_bp_per_day,
    -- Is the difference bigger than luck would give? (Welch's t-test)
    round((t.mean_ret - o.mean_ret) / sqrt(t.var_ret / t.n + o.var_ret / o.n), 2) AS t_stat
FROM stats t
JOIN stats o ON t.period = o.period AND o.window_type = 'Other days'
WHERE t.window_type = 'Turn of month'
ORDER BY 1;
