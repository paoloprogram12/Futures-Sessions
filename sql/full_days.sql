-- Full trading days: days with a normal New York session.
-- A normal day has 390 regular-hours minutes (9:30 a.m. to 4 p.m. ET).
-- Holiday half days have about 225. The cutoff of 370 keeps the four
-- days in March 2020 when trading paused for 15 minutes during the crash.

CREATE OR REPLACE VIEW full_days AS
SELECT trading_day
FROM bars
GROUP BY trading_day
HAVING SUM(CASE WHEN regular_hours THEN 1 ELSE 0 END) >= 370;
