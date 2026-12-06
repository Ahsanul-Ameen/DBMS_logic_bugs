-- CoevoDB F10 shape (4): row_number(ORDER BY v) with a frame that excludes the current row returns 0
-- Uses DuckDB-only syntax (ORDER BY inside the function call).
-- Correct: no value is 0 or negative.
CREATE TABLE t1(id INT, ch VARCHAR, v INT);
INSERT INTO t1 VALUES (1,'A',10),(2,'A',20),(3,'A',20),(4,'B',30),(5,'B',10),(6,'B',40),(7,'C',30),(NULL,'C',20);
SELECT row_number(ORDER BY v) OVER (PARTITION BY ch ORDER BY v, id ROWS BETWEEN 1 FOLLOWING AND 2 FOLLOWING) AS rn FROM t1;
