# Draft issue for duckdb/duckdb (not filed)

**Status, 30 October 2026: not filed, kept as a record.** DuckDB 2.0.0 (Linux and Windows) and main 8a36360cc6 of
30 October (Linux) gave 0 wrong answers in 1,000 runs. See the update of 30 October in `FINDINGS.md`. The text
below is the draft as of 25 October.

Title: `RANGE ... 0 PRECEDING` still splits peers intermittently after #23710 (#23664)

### What happens?

A `RANGE` frame ending in `0 PRECEDING` should end at the last peer of the current row (as `CURRENT ROW`
does in `RANGE` mode). #23664 reported that DuckDB ended it at the current row instead; #23710 fixed that.
On main the same wrong answer still comes back in a few percent of runs of the same query, each run on a
new in-memory database.

### To Reproduce

```sql
CREATE TABLE t(c0 INTEGER, c1 VARCHAR);
INSERT INTO t VALUES (1, 'x'), (-3, 'x'), (-3, 'x');
SELECT rowid, COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING) AS n
FROM t ORDER BY rowid;
```

Expected `n` = 3, 2, 2 (the two rows with `c0 = -3` are peers, so each frame holds both).

Observed with the CLI built from main 1641475ef1 (23 October 2026, v2.1.0-dev90066), 48 threads, one
`duckdb -c` process per run:

| Query | Runs | Wrong | Wrong answer |
|---|---|---|---|
| as above, default threads (48) | 1,000 | 25 | 3, 1, 1 |
| as above, `SET threads = 1` | 1,000 | 0 | — |
| with `EXCLUDE TIES` (expected 3, 1, 1), default threads | 1,000 | 41 | 3, 1, 0 |

On main fc2df0ff53 (4 October 2026) through JDBC the rates were 5 in 1,000 with default threads and 1 in
1,000 with `SET threads = 1`.

For comparison, 1.4.5 (before #23710) gives the wrong answer in 1,000 of 1,000 runs. Other aggregates over
the same frame (`COUNT(*)`, `SUM`, `MAX ... FILTER`, `FIRST_VALUE`, `string_agg`) show the same empty or
shortened frame for a tied row.

To see it:

```sh
for i in $(seq 1000); do duckdb -noheader -list -c "CREATE TABLE t(c0 INTEGER, c1 VARCHAR);
  INSERT INTO t VALUES (1, 'x'), (-3, 'x'), (-3, 'x');
  SELECT rowid, COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING) AS n
  FROM t ORDER BY rowid;" | tr '\n' ' '; echo; done | sort | uniq -c
```

Found by differential testing of window functions (a SQLancer-based oracle that runs the same window query
twice and compares); the campaign saw it with `COUNT`, `SUM` and `MAX ... FILTER` over such frames.

### OS:

Linux x86_64 (RHEL 9.8), 48 hardware threads, GCC 15.3

### DuckDB Version:

main 1641475ef1 (v2.1.0-dev90066, 23 October 2026); also main fc2df0ff53 (4 October 2026)

### DuckDB Client:

CLI (built from main); JDBC for the 4 October build; Python for 1.4.5

### Full Name / Affiliation:

Aaron Nguyen / The University of Texas at Dallas, Department of Computer Science

### What is the latest build you tested with?

main 1641475ef1 of 23 October 2026 (built from source)
