-- DuckDB: COUNT over RANGE ... 0 PRECEDING EXCLUDE TIES is sometimes wrong for tied rows.
-- The result varies between runs of this same script. Expected n, in rowid order: [3, 1, 1]
CREATE TABLE t(c0 INTEGER, c1 VARCHAR);
INSERT INTO t VALUES (1, 'x'), (-3, 'x'), (-3, 'x');
SELECT rowid, c0, c1, COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES) AS n FROM t ORDER BY rowid;
