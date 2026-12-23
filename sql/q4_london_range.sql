-- Question 4: If New York opens in the lower half of London's range,
-- does it hit London's low first?
-- London range: the high and low from 2:00 to 7:59 a.m. ET.
-- New York: 8:00 a.m. to 3:59 p.m. ET, matching the TradingView tool.
-- Baseline: distance. If price opens closer to the low, it should usually
-- reach the low first by chance. Under a random walk, the chance of hitting
-- the low first equals (distance to high) / (range size).

WITH

-- 1. Bars on full days, with the time as text like '08:00'.
b AS (
    SELECT x.trading_day, x.time_utc, strftime(x.time_ny, '%H:%M') AS hhmm, x.open, x.high, x.low
    FROM bars x
    JOIN full_days f USING (trading_day)
),

-- 2. London's high and low, and New York's first price.
setup AS (
    SELECT
        trading_day,
        max(high) FILTER (WHERE hhmm BETWEEN '02:00' AND '07:59') AS london_high,
        min(low)  FILTER (WHERE hhmm BETWEEN '02:00' AND '07:59') AS london_low,
        arg_min(open, time_utc) FILTER (WHERE hhmm BETWEEN '08:00' AND '15:59') AS ny_open
    FROM b
    GROUP BY 1
),

-- 3. The first minute New York touches London's low, and London's high.
touches AS (
    SELECT
        s.trading_day,
        min(b.time_utc) FILTER (WHERE b.low <= s.london_low)   AS first_low_touch,
        min(b.time_utc) FILTER (WHERE b.high >= s.london_high) AS first_high_touch
    FROM setup s
    JOIN b USING (trading_day)
    WHERE b.hhmm BETWEEN '08:00' AND '15:59'
    GROUP BY 1
),

-- 4. Where New York opened inside London's range (0 = at the low, 1 = at the high),
--    and which side it reached first.
days AS (
    SELECT
        s.trading_day,
        (s.ny_open - s.london_low) / (s.london_high - s.london_low) AS position,
        t.first_low_touch,
        t.first_high_touch,
        CASE
            WHEN t.first_low_touch IS NULL AND t.first_high_touch IS NULL THEN 'neither'
            WHEN t.first_high_touch IS NULL OR t.first_low_touch < t.first_high_touch THEN 'low'
            WHEN t.first_low_touch IS NULL OR t.first_high_touch < t.first_low_touch THEN 'high'
            ELSE 'same minute'
        END AS first_side
    FROM setup s
    JOIN touches t USING (trading_day)
    WHERE s.london_high > s.london_low
      AND s.ny_open > s.london_low AND s.ny_open < s.london_high  -- opened inside the range
),

-- 5. Label each day by which half New York opened in, and the side closer to the open.
labeled AS (
    SELECT
        *,
        CASE WHEN position < 0.5 THEN 'Lower half' ELSE 'Upper half' END AS opened_in,
        CASE WHEN position < 0.5 THEN 'low' ELSE 'high' END AS near_side,
        -- Random-walk chance of reaching the nearer side first
        CASE WHEN position < 0.5 THEN 1 - position ELSE position END AS chance_by_distance
    FROM days
    WHERE first_side IN ('low', 'high')
)

SELECT
    opened_in,
    CASE WHEN trading_day < DATE '2021-01-01' THEN '2010-2020' ELSE '2021-2026' END AS period,
    count(*) AS num_days,
    round(100 * avg((first_side = near_side)::INT), 1) AS pct_near_side_first,
    round(100 * avg(chance_by_distance), 1) AS pct_expected_by_distance,
    round(100 * avg((first_side = near_side)::INT) - 100 * avg(chance_by_distance), 1) AS edge_pct_points,
    round((avg((first_side = near_side)::INT) - avg(chance_by_distance))
          / sqrt(avg(chance_by_distance * (1 - chance_by_distance)) / count(*)), 2) AS t_stat
FROM labeled
GROUP BY 1, 2
ORDER BY 2, 1;
