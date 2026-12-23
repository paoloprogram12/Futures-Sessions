-- Question 7: Does the market rise in the 24 hours before Fed announcements?
-- Pre-FOMC window: 2 p.m. the day before to 2 p.m. on announcement day,
-- just before the statement (2 p.m. ET since 2013, 2:15 p.m. before that).
-- Baseline: the same 2 p.m.-to-2 p.m. return on every other day.
-- Periods: 2010-2015 (the original finding), 2016-2020 (when a later
-- study says it disappeared), and 2021-2026.

WITH

-- 1. The 2 p.m. price on every full day.
--    The bar stamped 1:59 p.m. ends at 2:00, so its close is the 2 p.m. price.
at_2pm AS (
    SELECT
        b.trading_day,
        arg_max(b.close, b.time_utc) FILTER (WHERE strftime(b.time_ny, '%H:%M') <= '13:59') AS price
    FROM bars b
    JOIN full_days f USING (trading_day)
    WHERE b.regular_hours
    GROUP BY 1
),

-- 2. Each day's 24-hour return, labeled as a Fed day or not.
returns AS (
    SELECT
        a.trading_day,
        ln(a.price / lag(a.price) OVER (ORDER BY a.trading_day)) AS ret,
        f.announcement_day IS NOT NULL AS is_fomc
    FROM at_2pm a
    LEFT JOIN fomc_days f ON f.announcement_day = a.trading_day
),

-- 3. Average each group, by period.
stats AS (
    SELECT
        CASE
            WHEN trading_day < DATE '2016-01-01' THEN '2010-2015'
            WHEN trading_day < DATE '2021-01-01' THEN '2016-2020'
            ELSE '2021-2026'
        END AS period,
        is_fomc,
        count(*) AS n,
        avg(ret) AS mean_ret,
        var_samp(ret) AS var_ret,
        avg((ret > 0)::INT) AS pct_up
    FROM returns
    WHERE ret IS NOT NULL
    GROUP BY 1, 2
)

SELECT
    f.period,
    f.n AS fed_days,
    round(10000 * f.mean_ret, 1) AS fed_bp,
    round(10000 * o.mean_ret, 1) AS other_bp,
    round(100 * f.pct_up, 0) AS fed_pct_up,
    round(100 * o.pct_up, 0) AS other_pct_up,
    -- Is the difference bigger than luck would give? (Welch's t-test)
    round((f.mean_ret - o.mean_ret) / sqrt(f.var_ret / f.n + o.var_ret / o.n), 2) AS t_stat
FROM stats f
JOIN stats o ON f.period = o.period AND NOT o.is_fomc
WHERE f.is_fomc
ORDER BY 1;
