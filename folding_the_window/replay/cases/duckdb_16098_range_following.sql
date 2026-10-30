-- DuckDB #16098: RANGE BETWEEN 1 FOLLOWING AND 1 FOLLOWING returns a row it should not (regression in 1.2.0)
-- https://github.com/duckdb/duckdb/issues/16098
-- The reporter's data file is not public. This is our own synthetic table of the same shape:
-- each customer has sales in some years only, so "next year" is often missing and must be NULL.
-- Correct: the last query returns 0 (recomputing the same window gives the same value).
CREATE TABLE year_total_small AS
SELECT (i * 7919) % 30000 AS sale_customer__id, 2000 + (i * 31) % 23 AS sale_date__year, i % 1000 AS year_total
FROM range(400000) r(i);
CREATE TABLE yt AS SELECT sale_customer__id, sale_date__year, SUM(year_total) AS year_total
FROM year_total_small GROUP BY ALL;
CREATE TABLE without_where_small AS
SELECT sale_customer__id, year_total,
  first(year_total) OVER (PARTITION BY sale_customer__id ORDER BY sale_date__year RANGE BETWEEN 1 FOLLOWING AND 1 FOLLOWING) AS next_year,
  sale_date__year
FROM yt;
SELECT COUNT(*) AS rows_that_changed_on_recompute FROM (
  SELECT next_year,
    first(year_total) OVER (PARTITION BY sale_customer__id ORDER BY sale_date__year RANGE BETWEEN 1 FOLLOWING AND 1 FOLLOWING) AS recompute_next_year
  FROM without_where_small) WHERE next_year IS DISTINCT FROM recompute_next_year;
SELECT COUNT(*) AS rows_that_differ_from_self_join FROM without_where_small a
WHERE next_year IS DISTINCT FROM (SELECT b.year_total FROM yt b WHERE b.sale_customer__id = a.sale_customer__id AND b.sale_date__year = a.sale_date__year + 1);
