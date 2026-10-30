-- CoevoDB F10 shape (1): ntile(2 ORDER BY v) over a FOLLOWING-only frame crashes the process (SIGFPE)
-- Uses DuckDB-only syntax (ORDER BY inside the function call).
CREATE TABLE t1(id INT, ch VARCHAR, v INT);
INSERT INTO t1 VALUES (1,'A',10),(2,'A',20),(3,'A',20),(4,'B',30),(5,'B',10),(6,'B',40),(7,'C',30),(NULL,'C',20);
SELECT ntile(2 ORDER BY v) OVER (ORDER BY v ROWS BETWEEN 2 FOLLOWING AND 1 FOLLOWING) AS nt FROM t1;
