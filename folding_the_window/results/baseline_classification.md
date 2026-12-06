# Classification of the 9 baseline reports

The baselines of the campaign (`campaign24_b24.md`, `eet_baseline.md`) produced 9 reports: 7 from SQLancer's
oracles (5 seeds x 1 hour per engine and oracle) and 2 from EET on PostgreSQL. None is a confirmed bug.

| # | Engine | Oracle | Log | Class | Cause |
|---|---|---|---|---|---|
| 1 | SQLite | TLP | `runs24/b24_sqlite3_QUERY_PARTITIONING_seed2_seg1.txt` | false alarm | compound view: affinity of its column is indeterminate |
| 2 | SQLite | TLP | `runs24/b24_sqlite3_QUERY_PARTITIONING_seed4_seg1.txt` | false alarm | bare columns beside a `MAX` that several rows reach |
| 3 | SQLite | TLP (aggregate) | `runs24/b24_sqlite3_QUERY_PARTITIONING_seed5_seg1.txt` (first report) | false alarm | compound view (`EXCEPT`): affinity of its column is indeterminate |
| 4 | SQLite | TLP | `runs24/b24_sqlite3_QUERY_PARTITIONING_seed5_seg1.txt` (second report) | false alarm | `GROUP BY` on an `RTRIM` column returns `''` or `' '` for the same group |
| 5 | SQLite | NoREC | `runs24/b24_sqlite3_NoREC_seed3_seg1.txt` | false alarm | bare columns beside a `MIN` that 31 rows reach |
| 6 | SQLite | CODDTest | `runs24/b24_sqlite3_CODDTest_seed4_seg1.txt` | false alarm | `GROUP_CONCAT` without `ORDER BY`: same 1,729 elements in another order |
| 7 | DuckDB | NoREC | `runs24/b24_duckdb_NOREC_seed4_seg1.txt` | internal error, not a wrong result | `INTERNAL Error: Attempted to access index 0 within vector of size 0`, the message of the fixed issue #25713 |
| 8 | PostgreSQL | EET | `runs/eet_bugs/postgres_postgres_i3_run1/` | not classifiable | the triggering statements were not saved |
| 9 | PostgreSQL | EET | `runs/eet_bugs/postgres_postgres_i4_run1/` | not classifiable | the triggering statements were not saved |

Totals: 6 false alarms, 1 internal error with a known message, 2 not classifiable, 0 confirmed bugs.

## How each was classified

**SQLite (1 to 5).** `investigations/baseline_triage/replay_sqlite_reports.py` rebuilds each database from the
log that follows the report and runs the two compared queries. All five mismatches reproduce with the sqlite3
shell 3.54.0 (release of 2026-04-09), so they do not depend on the trunk build of the campaign. The causes:

* **1 and 3, compound views.** View `v0` of report 1 is `SELECT DISTINCT (... IS TRUE) FROM vt0 UNION ALL SELECT
  CAST(CAST(c0 AS BLOB) AS NUMERIC) FROM vt0`; the view of report 3 is `SELECT DISTINCT CAST(... AS TEXT) FROM t0
  EXCEPT SELECT MAX(c0) FROM t0`. The two parts of each compound have different affinities. The same rows fall
  out of all three TLP partitions (`p`, `NOT p`, `p IS NULL`), each evaluated in its own query, which fits a
  comparison done with a different affinity in different queries. SQLite documents this ("Ambiguous Column
  Affinity For Compound Views", datatype3.html, section 3.3.1): which part determines the affinity is
  indeterminate and "might be different at different times within the same query".
* **2 and 5, bare columns.** Both views are aggregate queries with one `MIN` or `MAX` and bare columns. In
  report 2 several rows reach `MAX(c1) = x''`; in report 5, 31 rows reach `MIN(...) = 0`. SQLite documents that
  the bare values then come from any of those rows and that "the choice is arbitrary" (lang_select.html,
  section 2.5 "Bare columns in an aggregate query"). The two compared queries took different rows.
* **4, RTRIM.** `t0.c0` has collation `RTRIM`, and the table holds both `''` and `' '`, which are equal under it.
  Both queries return 16 groups; they differ only in which of the two equal values represents the group.

**CODDTest (6).** The compared values are two `GROUP_CONCAT` results. Split at the commas, both contain the same
1,729 elements; only their order differs, and `GROUP_CONCAT` without `ORDER BY` has no defined order.

**DuckDB (7).** NoREC reported an internal error, not a difference between results. The message is the one of
DuckDB issue #25713, a fixed race; the folding oracle hit the same message once in the campaign (`REPORT.md`).
DuckDB is not installed here, so this one was not replayed.

**EET (8, 9).** `eet_summary.py` expects `origin.sql` and `eet.sql` for each report, but the two directories hold
only `db_setup.sql` and the database dump. The log of instance 4 shows a different row count for an `UPDATE`
(21 against 20, reduced to 3 against 2) but not the statements, so neither report can be checked.

## Effect on the comparison

The baselines' 9 reports contain no confirmed bug, so the equal-time comparison in
`stats/results/statistics_first_hour.md` counted false alarms and an internal error on the baseline side.
