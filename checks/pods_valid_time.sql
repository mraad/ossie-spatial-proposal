-- Check of SPATIAL-PROPOSAL.md §4.2 and §4.3 on PODS rows: valid_time {start: from_date, end: to_date}.
-- The same text runs on DuckDB and on PostGIS, after pods_setup.duckdb.sql or pods_setup.pg.sql.
-- A null bound is open. Each value is "end read as exclusive / end read as an inclusive day" where two numbers show.

-- 1. rows / rows with a start / rows with an end
SELECT '1 rows/start/end' AS q, k, v FROM (
  SELECT 'calibration_point' AS k, CAST(count(*) AS VARCHAR) || '/' || CAST(count(from_date) AS VARCHAR) || '/' || CAST(count(to_date) AS VARCHAR) AS v FROM calibration_point
  UNION ALL SELECT 'centerline', CAST(count(*) AS VARCHAR) || '/' || CAST(count(from_date) AS VARCHAR) || '/' || CAST(count(to_date) AS VARCHAR) FROM centerline
  UNION ALL SELECT 'pipe_segment', CAST(count(*) AS VARCHAR) || '/' || CAST(count(from_date) AS VARCHAR) || '/' || CAST(count(to_date) AS VARCHAR) FROM pipe_segment
  UNION ALL SELECT 'valve', CAST(count(*) AS VARCHAR) || '/' || CAST(count(from_date) AS VARCHAR) || '/' || CAST(count(to_date) AS VARCHAR) FROM valve
) x ORDER BY k;

-- 2. rows valid at an instant
WITH u AS (
  SELECT from_date, to_date FROM calibration_point UNION ALL SELECT from_date, to_date FROM centerline
  UNION ALL SELECT from_date, to_date FROM pipe_segment UNION ALL SELECT from_date, to_date FROM valve
),
t(label, t_at) AS (VALUES
  ('1972-03-30 00:00 before the start', TIMESTAMP '1972-03-30 00:00:00'),
  ('1972-03-31 00:00 the start instant', TIMESTAMP '1972-03-31 00:00:00'),
  ('2026-12-06 00:00', TIMESTAMP '2026-12-06 00:00:00')
)
SELECT '2 valid at' AS q, t.label AS k,
  CAST(count(*) FILTER (WHERE (u.from_date IS NULL OR u.from_date <= t.t_at) AND (u.to_date IS NULL OR t.t_at < u.to_date)) AS VARCHAR) || '/' ||
  CAST(count(*) FILTER (WHERE (u.from_date IS NULL OR u.from_date <= t.t_at) AND (u.to_date IS NULL OR t.t_at < u.to_date + INTERVAL '1 day')) AS VARCHAR) AS v
FROM t CROSS JOIN u GROUP BY t.label ORDER BY t.label;

-- 3. temporal relationship valve -> pipe_segment, predicate intersects
SELECT '3 valve intersects pipe_segment in time' AS q, 'pairs' AS k, CAST(count(*) AS VARCHAR) AS v
FROM valve a JOIN pipe_segment b ON
  (COALESCE(a.from_date, TIMESTAMP '-infinity') < COALESCE(b.to_date, TIMESTAMP 'infinity')
   AND COALESCE(b.from_date, TIMESTAMP '-infinity') < COALESCE(a.to_date, TIMESTAMP 'infinity'))
  OR COALESCE(a.from_date, TIMESTAMP '-infinity') = COALESCE(b.from_date, TIMESTAMP '-infinity');

-- 4. spatial and temporal relationship: calibration_point within a distance of pipe_segment, valid at the same time
WITH d(label, m) AS (VALUES ('within 001 m', 1.0), ('within 100 m', 100.0))
SELECT '4 calibration_point near pipe_segment in space and time: pairs/points' AS q, d.label AS k,
       CAST(count(*) AS VARCHAR) || '/' || CAST(count(DISTINCT a.fid) AS VARCHAR) AS v
FROM d CROSS JOIN calibration_point a JOIN pipe_segment b ON ST_DWithin(a.g_m, b.g_m, d.m)
  AND ((COALESCE(a.from_date, TIMESTAMP '-infinity') < COALESCE(b.to_date, TIMESTAMP 'infinity')
        AND COALESCE(b.from_date, TIMESTAMP '-infinity') < COALESCE(a.to_date, TIMESTAMP 'infinity'))
       OR COALESCE(a.from_date, TIMESTAMP '-infinity') = COALESCE(b.from_date, TIMESTAMP '-infinity'))
GROUP BY d.label ORDER BY d.label;

-- 5. WHAT-IF, not in the data: the first pipe segment is retired with 2020-06-30 stored as its last valid day,
--    and the second segment replaces it from 2020-07-01. Valid segments of the two at an instant.
WITH r AS (SELECT fid, from_date, to_date, row_number() OVER (ORDER BY fid) AS rn FROM pipe_segment),
w AS (
  SELECT CASE WHEN rn = 1 THEN from_date ELSE TIMESTAMP '2020-07-01 00:00:00' END AS s,
         CASE WHEN rn = 1 THEN TIMESTAMP '2020-06-30 00:00:00' ELSE to_date END AS e
  FROM r WHERE rn <= 2
),
t(label, t_at) AS (VALUES ('2020-06-30 12:00', TIMESTAMP '2020-06-30 12:00:00'), ('2020-07-01 00:00', TIMESTAMP '2020-07-01 00:00:00'))
SELECT '5 what-if valid segments' AS q, t.label AS k,
  CAST(count(*) FILTER (WHERE w.s <= t.t_at AND (w.e IS NULL OR t.t_at < w.e)) AS VARCHAR) || '/' ||
  CAST(count(*) FILTER (WHERE w.s <= t.t_at AND (w.e IS NULL OR t.t_at < w.e + INTERVAL '1 day')) AS VARCHAR) AS v
FROM t CROSS JOIN w GROUP BY t.label ORDER BY t.label;
