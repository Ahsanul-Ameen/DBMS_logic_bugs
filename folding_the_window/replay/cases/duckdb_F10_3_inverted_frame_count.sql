-- CoevoDB F10 shape (3): COUNT(*) over an inverted (empty) ROWS frame returns negative numbers
-- Source: github.com/guaiyoui/co-logic-bugs  duckdb/F10_window_frame_underflow.sql  (unreviewed collection; replay target only)
-- Correct: every value is 0.
CREATE TABLE t1(id INT, ch VARCHAR, v INT);
INSERT INTO t1 VALUES (1,'A',10),(2,'A',20),(3,'A',20),(4,'B',30),(5,'B',10),(6,'B',40),(7,'C',30),(NULL,'C',20);
SELECT count(*) OVER (ORDER BY v ROWS BETWEEN 1 PRECEDING AND 5 PRECEDING) AS c FROM t1;
