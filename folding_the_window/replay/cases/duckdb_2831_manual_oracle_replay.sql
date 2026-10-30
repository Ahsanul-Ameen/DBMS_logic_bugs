-- Manual replay of DuckDB #2831 with the query pairs our oracles generate.
-- SQLancer's DuckDB table generator cannot drive release 0.3.1 (its CREATE INDEX and error messages differ),
-- so the oracle queries are run here on the bug report's own table.
CREATE TABLE testing AS
SELECT x, ROUND(x * 0.333, 0) % 3 AS y FROM generate_series(0, 10) tbl(x);
-- equivalence oracle, "FILTER = CASE inside the aggregate": the two columns must be equal
SELECT 'equivalence' AS oracle, COUNT(*) AS rows_where_left_differs_from_right FROM (
  SELECT SUM(x) FILTER (WHERE x > 4) OVER (PARTITION BY y) AS l,
         SUM(CASE WHEN x > 4 THEN x END) OVER (PARTITION BY y) AS r FROM testing) WHERE l IS DISTINCT FROM r;
-- folding oracle, GROUP BY helper: the window value must equal the plain aggregate of its partition
SELECT 'folding' AS oracle, COUNT(*) AS rows_where_window_differs_from_group_by FROM (
  SELECT y, SUM(x) FILTER (WHERE x > 4) OVER (PARTITION BY y) AS w FROM testing) q
  JOIN (SELECT y, SUM(x) FILTER (WHERE x > 4) AS g FROM testing GROUP BY y) h ON h.y = q.y
WHERE w <> g OR (w IS NULL) <> (g IS NULL);

