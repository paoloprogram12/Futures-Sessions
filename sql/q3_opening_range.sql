-- Question 3: When price breaks the opening range, does it keep going?
-- Opening range: the high and low from 9:30 to 9:45 a.m. ET.
-- Break: the first one-minute bar after 9:45 that closes above the high or below the low.
-- Kept going: the 4 p.m. close is still beyond the side that broke.
-- Baseline: the same test on a noon range (12:00 to 12:15), to see if the open is special.

WITH

-- 1. The two windows we compare.
windows AS (
    SELECT * FROM (VALUES
        ('Opening range', '09:30', '09:44'),
        ('Noon range (baseline)', '12:00', '12:14')
    ) AS w(name, range_start, range_end)
),

-- 2. Regular-hours bars on full days, with the time as text like '09:31'.
rth AS (
    SELECT b.trading_day, b.time_utc, strftime(b.time_ny, '%H:%M') AS hhmm, b.high, b.low, b.close
    FROM bars b
    JOIN full_days f USING (trading_day)
    WHERE b.regular_hours
),

-- 3. Each day's range high and low, plus the 4 p.m. close.
ranges AS (
    SELECT
        w.name,
        r.trading_day,
        max(r.high) FILTER (WHERE r.hhmm BETWEEN w.range_start AND w.range_end) AS range_high,
        min(r.low)  FILTER (WHERE r.hhmm BETWEEN w.range_start AND w.range_end) AS range_low,
        arg_max(r.close, r.time_utc) AS close_4pm
    FROM rth r CROSS JOIN windows w
    GROUP BY 1, 2
),

-- 4. Every bar after the range that closes outside it.
breaks AS (
    SELECT
        g.name, g.trading_day, r.time_utc,
        CASE WHEN r.close > g.range_high THEN 'up' ELSE 'down' END AS direction
    FROM ranges g
    JOIN windows w USING (name)
    JOIN rth r USING (trading_day)
    WHERE r.hhmm > w.range_end
      AND (r.close > g.range_high OR r.close < g.range_low)
),

-- 5. Keep only the first break of each day.
first_break AS (
    SELECT name, trading_day, arg_min(direction, time_utc) AS direction
    FROM breaks
    GROUP BY 1, 2
),

-- 6. Did the 4 p.m. close stay beyond the side that broke? And by how many points?
outcomes AS (
    SELECT
        g.name,
        g.trading_day,
        CASE WHEN fb.direction = 'up' THEN g.close_4pm > g.range_high
             ELSE g.close_4pm < g.range_low END AS kept_going,
        CASE WHEN fb.direction = 'up' THEN g.close_4pm - g.range_high
             ELSE g.range_low - g.close_4pm END AS points_past_level,
        (g.range_high - g.range_low) AS range_points
    FROM ranges g
    JOIN first_break fb USING (name, trading_day)
    WHERE g.range_high > g.range_low  -- skip the rare day with a zero-point range
)

SELECT
    name,
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    count(*) AS days_with_break,
    round(100 * avg(kept_going::INT), 1) AS pct_kept_going,
    round(avg(points_past_level / range_points), 2) AS avg_move_in_ranges,
    round(avg(points_past_level / range_points)
          / (stddev(points_past_level / range_points) / sqrt(count(*))), 2) AS t_stat
FROM outcomes
GROUP BY 1, 2
ORDER BY 2, 1 DESC;
