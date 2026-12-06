-- Check of SPATIAL-PROPOSAL.md §4.2: valid time is [start, end). end_inclusive marks a stored last day.
-- The same text runs on DuckDB and on PostgreSQL / PostGIS. Each row must end with ok = yes.
-- Query 1: intersects for each pair. Query 2: which rows are valid at one instant.
WITH p(name, kind, s, e, incl) AS (VALUES
  ('A', 'date', TIMESTAMP '2024-01-01 00:00:00', TIMESTAMP '2024-03-31 00:00:00', true),   -- Jan 1 .. Mar 31, last day stored
  ('B', 'date', TIMESTAMP '2024-04-01 00:00:00', TIMESTAMP '2024-06-30 00:00:00', true),   -- Apr 1 .. Jun 30, last day stored
  ('C', 'date', TIMESTAMP '2024-01-01 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),  -- the period of A, half-open
  ('D', 'ts',   TIMESTAMP '2024-03-31 14:00:00', TIMESTAMP '2024-04-02 00:00:00', false),
  ('E', 'ts',   TIMESTAMP '2024-03-30 00:00:00', TIMESTAMP '2024-04-01 00:00:00', true),   -- end instant included
  ('F', 'ts',   TIMESTAMP '2024-03-30 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),
  ('G', 'ts',   TIMESTAMP '2024-04-01 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),  -- an instant
  ('H', 'ts',   TIMESTAMP '2024-03-31 00:00:00', TIMESTAMP '2024-03-31 00:00:00', false)   -- an instant
),
-- the rule: an inclusive Date end becomes end + 1 day; an inclusive DateTime end keeps its instant
n AS (
  SELECT name, s,
         CASE WHEN kind = 'date' AND incl THEN e + INTERVAL '1 day' ELSE e END AS e,
         (incl AND kind = 'ts') AS incl
  FROM p
),
want(a, b, w) AS (VALUES
  ('A','B','no'), ('A','C','yes'), ('A','D','yes'), ('A','E','yes'), ('A','F','yes'), ('A','G','no'), ('A','H','yes'),
  ('B','C','no'), ('B','D','yes'), ('B','E','yes'), ('B','F','no'), ('B','G','yes'), ('B','H','no'),
  ('C','D','yes'), ('C','E','yes'), ('C','F','yes'), ('C','G','no'), ('C','H','yes'),
  ('D','E','yes'), ('D','F','yes'), ('D','G','yes'), ('D','H','no'),
  ('E','F','yes'), ('E','G','yes'), ('E','H','yes'),
  ('F','G','no'), ('F','H','yes'),
  ('G','H','no')
),
r AS (
  SELECT a.name AS a, b.name AS b,
         CASE WHEN ((a.s < b.e OR (b.incl AND a.s = b.e)) AND (b.s < a.e OR (a.incl AND b.s = a.e))) OR a.s = b.s
              THEN 'yes' ELSE 'no' END AS intersects
  FROM n a JOIN n b ON a.name < b.name
)
SELECT r.a, r.b, r.intersects, want.w AS expected, CASE WHEN r.intersects = want.w THEN 'yes' ELSE 'NO' END AS ok
FROM r JOIN want ON want.a = r.a AND want.b = r.b
ORDER BY r.a, r.b;

WITH p(name, kind, s, e, incl) AS (VALUES
  ('A', 'date', TIMESTAMP '2024-01-01 00:00:00', TIMESTAMP '2024-03-31 00:00:00', true),
  ('B', 'date', TIMESTAMP '2024-04-01 00:00:00', TIMESTAMP '2024-06-30 00:00:00', true),
  ('C', 'date', TIMESTAMP '2024-01-01 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),
  ('D', 'ts',   TIMESTAMP '2024-03-31 14:00:00', TIMESTAMP '2024-04-02 00:00:00', false),
  ('E', 'ts',   TIMESTAMP '2024-03-30 00:00:00', TIMESTAMP '2024-04-01 00:00:00', true),
  ('F', 'ts',   TIMESTAMP '2024-03-30 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),
  ('G', 'ts',   TIMESTAMP '2024-04-01 00:00:00', TIMESTAMP '2024-04-01 00:00:00', false),
  ('H', 'ts',   TIMESTAMP '2024-03-31 00:00:00', TIMESTAMP '2024-03-31 00:00:00', false)
),
n AS (
  SELECT name, s,
         CASE WHEN kind = 'date' AND incl THEN e + INTERVAL '1 day' ELSE e END AS e,
         (incl AND kind = 'ts') AS incl
  FROM p
),
t(label, t_at) AS (VALUES
  ('Mar 31 12:00', TIMESTAMP '2024-03-31 12:00:00'),
  ('Apr 1 00:00',  TIMESTAMP '2024-04-01 00:00:00')
),
want(label, w) AS (VALUES ('Mar 31 12:00', 'A C E F'), ('Apr 1 00:00', 'B D E G'))
SELECT t.label, string_agg(n.name, ' ' ORDER BY n.name) AS valid, want.w AS expected,
       CASE WHEN string_agg(n.name, ' ' ORDER BY n.name) = want.w THEN 'yes' ELSE 'NO' END AS ok
FROM t JOIN n ON n.s <= t.t_at AND (t.t_at < n.e OR (n.incl AND t.t_at = n.e) OR n.s = t.t_at)
       JOIN want ON want.label = t.label
GROUP BY t.label, want.w
ORDER BY t.label;
