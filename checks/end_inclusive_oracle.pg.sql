-- PostgreSQL only: the rule of end_inclusive.sql against PostgreSQL's own range types and the && operator.
-- Each row must end with ok = yes. daterange shows the canonical form of an inclusive date end.
SELECT daterange(DATE '2024-01-01', DATE '2024-03-31', '[]')::text AS inclusive_date_range_is_stored_as;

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
)
SELECT a.name AS a, b.name AS b,
       ((a.s < b.e OR (b.incl AND a.s = b.e)) AND (b.s < a.e OR (a.incl AND b.s = a.e))) OR a.s = b.s AS rule,
       tsrange(a.s, a.e, CASE WHEN a.incl OR a.s = a.e THEN '[]' ELSE '[)' END)
         && tsrange(b.s, b.e, CASE WHEN b.incl OR b.s = b.e THEN '[]' ELSE '[)' END) AS range_overlap,
       CASE WHEN (((a.s < b.e OR (b.incl AND a.s = b.e)) AND (b.s < a.e OR (a.incl AND b.s = a.e))) OR a.s = b.s)
                 = (tsrange(a.s, a.e, CASE WHEN a.incl OR a.s = a.e THEN '[]' ELSE '[)' END)
                    && tsrange(b.s, b.e, CASE WHEN b.incl OR b.s = b.e THEN '[]' ELSE '[)' END))
            THEN 'yes' ELSE 'NO' END AS ok
FROM n a JOIN n b ON a.name < b.name
ORDER BY a.name, b.name;
