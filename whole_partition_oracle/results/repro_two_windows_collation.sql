-- Candidate SQLite bug found by the window-folding oracle.
-- Run:  sqlite3 :memory: < repro_two_windows_collation.sql
-- A window MAX(a) is compared with a column c that has a different collation than a.
-- Documented rule: the window result has no collation, so c's NOCASE decides, and 'b ' = 'B ' is true (1).
-- The plain aggregate and the single-window versions return 1. When the query has two windows with
-- DIFFERENT definitions the comparison returns 0 (it appears to use a's BINARY collation instead).
-- The first five rows print 1 (correct); the last three print 0 (wrong).

CREATE TABLE t(k INTEGER PRIMARY KEY, a TEXT COLLATE BINARY, p INTEGER, c TEXT COLLATE NOCASE);
INSERT INTO t VALUES (1, 'b ', 0, 'B ');

SELECT 'ground truth: plain comparison         ', 'b ' = c FROM t;
SELECT 'plain aggregate MAX(a)                 ', (SELECT MAX(a) FROM t) = c FROM t;
SELECT 'one window                             ', MAX(a) OVER (PARTITION BY p) = c FROM t;
SELECT 'two windows, IDENTICAL definitions     ', COUNT(*) OVER (PARTITION BY p),
       MAX(a) OVER (PARTITION BY p) = c FROM t;
SELECT 'two windows, comparison in 1st column  ', MAX(a) OVER (PARTITION BY p) = c,
       COUNT(*) OVER (PARTITION BY a) FROM t;
-- wrong results (0) below
SELECT 'two windows, different PARTITION BY    ', COUNT(*) OVER (PARTITION BY a),
       MAX(a) OVER (PARTITION BY p) = c FROM t;
SELECT 'two windows, other window is OVER ()   ', COUNT(*) OVER (),
       MAX(a) OVER (PARTITION BY p) = c FROM t;
SELECT 'two windows, same PARTITION BY + ORDER ', COUNT(*) OVER (PARTITION BY p),
       MAX(a) OVER (PARTITION BY p ORDER BY k ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) = c FROM t;

-- Both columns RTRIM, so the window argument has the same collation as c: still wrong, i.e. BINARY is used.
CREATE TABLE u(k INTEGER PRIMARY KEY, p INTEGER, a TEXT COLLATE RTRIM, c TEXT COLLATE RTRIM);
INSERT INTO u VALUES (1, 0, 'b ', 'b');
SELECT 'RTRIM: one window                      ', max(a) OVER (PARTITION BY p) = c FROM u;
SELECT 'RTRIM: two windows, W = c (wrong: 0)   ', count(*) OVER (ORDER BY k), max(a) OVER (PARTITION BY p) = c FROM u;
SELECT 'RTRIM: two windows, c = W              ', count(*) OVER (ORDER BY k), c = max(a) OVER (PARTITION BY p) FROM u;
SELECT 'RTRIM: two windows, first_value (wrong)', count(*) OVER (ORDER BY k), first_value(a) OVER (PARTITION BY p ORDER BY k) = c FROM u;
