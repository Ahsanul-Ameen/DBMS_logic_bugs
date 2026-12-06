-- CoevoDB F2 (DuckDB #24629, fixed by PR #24685): PARTITION BY a, a is merged with PARTITION BY a, b
-- Source: github.com/guaiyoui/co-logic-bugs  duckdb/F2_window_dup_partition.sql  (unreviewed collection; replay target only)
-- Correct: all four values are 30.
CREATE TABLE src(a INTEGER, b INTEGER, v INTEGER);
INSERT INTO src VALUES (1, 1, 10), (1, 2, 20);
SELECT SUM(v) OVER (PARTITION BY a, b) AS w_ab, SUM(v) OVER (PARTITION BY a, a) AS w_aa FROM src ORDER BY b;
