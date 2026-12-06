-- DuckDB #2831: a FILTER clause on a window aggregate was silently ignored (reported on 0.3.1)
-- https://github.com/duckdb/duckdb/issues/2831
-- Correct: the filtered columns differ from plain_window.
CREATE TABLE testing AS
SELECT x, ROUND(x * 0.333, 0) % 3 AS y, ROUND(x * 0.333, 0) % 3 AS z
FROM generate_series(0, 10) tbl(x);
SELECT x, y, z,
  AVG(x) OVER (PARTITION BY y) AS plain_window,
  AVG(x) FILTER (WHERE x = 0) OVER (PARTITION BY y) AS x_filtered_window,
  AVG(x) FILTER (WHERE z = 0) OVER (PARTITION BY y) AS z_filtered_window
FROM testing ORDER BY y, x;
