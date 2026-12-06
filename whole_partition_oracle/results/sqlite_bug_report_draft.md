# Draft report for the SQLite forum (not posted)

Where: https://sqlite.org/forum (new post). Posting is a decision for the team; nothing has been sent.

---

**Title:** Comparison with a window MIN/MAX result uses the wrong collation when the query has two different windows

**Versions:** 3.43.2, 3.45.3, 3.53.3 (CLI), and 3.55.0 (trunk 2026-10-28, check-in 994f05ccd1, in the online fiddle). All give the same result.

**Test case:**

```sql
CREATE TABLE t(k INTEGER PRIMARY KEY, a TEXT COLLATE BINARY, p INTEGER, c TEXT COLLATE NOCASE);
INSERT INTO t VALUES (1, 'b ', 0, 'B ');

SELECT 'b ' = c FROM t;                                                     -- 1
SELECT (SELECT max(a) FROM t) = c FROM t;                                   -- 1
SELECT max(a) OVER (PARTITION BY p) = c FROM t;                             -- 1
SELECT count(*) OVER (PARTITION BY p), max(a) OVER (PARTITION BY p) = c FROM t;  -- 1, 1
SELECT max(a) OVER (PARTITION BY p) = c, count(*) OVER (PARTITION BY a) FROM t;  -- 1, 1

SELECT count(*) OVER (PARTITION BY a), max(a) OVER (PARTITION BY p) = c FROM t; -- 1, 0
SELECT count(*) OVER (),               max(a) OVER (PARTITION BY p) = c FROM t; -- 1, 0
SELECT count(*) OVER (PARTITION BY p),
       max(a) OVER (PARTITION BY p ORDER BY k ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) = c
FROM t;                                                                     -- 1, 0
```

**Expected:** 1 for the comparison in every query. The window result is not a column, so by the rules in "Collating Sequences" the collation of the column `c` (NOCASE) decides, and `'b '` equals `'B '` under NOCASE. The plain aggregate, the single-window query and the query with two identical windows all return 1.

**Actual:** when the query has two windows with different definitions (different PARTITION BY, a different ORDER BY or frame, or one of them `OVER ()`), and the compared window comes after the other one in the select list, the comparison `window result = column` returns 0: it is evaluated with BINARY instead of the column's collation. It is not the collation of the window's argument: with both columns RTRIM the same thing happens (second test case below). Written the other way round (`column = window result`), or with a single window, the comparison uses the column's collation. Seen with the results of min, max, lag, lead, first_value, last_value and nth_value.

```sql
CREATE TABLE u(k INTEGER PRIMARY KEY, p INTEGER, a TEXT COLLATE RTRIM, c TEXT COLLATE RTRIM);
INSERT INTO u VALUES (1, 0, 'b ', 'b');
SELECT max(a) OVER (PARTITION BY p) = c FROM u;                                   -- 1
SELECT count(*) OVER (ORDER BY k), max(a) OVER (PARTITION BY p) = c FROM u;       -- 1, 0 (expected 1, 1)
SELECT count(*) OVER (ORDER BY k), c = max(a) OVER (PARTITION BY p) FROM u;       -- 1, 1
SELECT count(*) OVER (ORDER BY k), first_value(a) OVER (PARTITION BY p ORDER BY k) = c FROM u;  -- 1, 0
```

**Related:** ticket [9ece23d2] ("Default collation sequences and affinities lost when window function added to query"), fixed by check-in 62742fd264 (2019-07-08), covers a plain column losing its collation when a window function is present (test `window9.test` 2.x). This case is different: a plain column keeps its collation here; what goes wrong is a comparison whose left operand is a window function result, and only when a second, differently defined window is present. It is present in every version tried, including current trunk.

**How it was found:** automated testing of window functions (comparing each window query with the same query where the window value is replaced by its computed literal).
