-- CoevoDB F10 shape (2): ntile(2 ORDER BY ch) over a frame that excludes the current row raises an INTERNAL error
-- Uses DuckDB-only syntax (ORDER BY inside the function call).
CREATE TABLE t1(id INT, ch VARCHAR, v INT);
INSERT INTO t1 VALUES (1,'A',10),(2,'A',20),(3,'A',20),(4,'B',30),(5,'B',10),(6,'B',40),(7,'C',30),(NULL,'C',20);
SELECT ntile(2 ORDER BY ch) OVER (ORDER BY ch ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING) AS nt FROM t1;
