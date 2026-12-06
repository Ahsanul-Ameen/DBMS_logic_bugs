# Classification of the 9 baseline reports

The 1-hour baseline runs (`folding_the_window/results/campaign24_b24.md`, `eet_baseline.md`) produced 7 SQLancer oracle
reports and 2 EET logic-bug reports. Each was located in the saved output and checked for what it would take to
replay it. Method: the SQLancer reports were found with the same rule `aggregate24.py` uses (an `AssertionError`
that is not raised by `SQLQueryAdapter.checkException`); the source line of the bare TLP assertion was read in
SQLancer at commit `d8e6b158`; the EET reports were read in `folding_the_window/runs/eet_bugs/`.

| # | Engine | Oracle | Report | What was saved | Replayable? |
|---|---|---|---|---|---|
| 1 | DuckDB | NoREC (seed 4) | "Found a potential bug, please check log for detail" | the message only; SQLancer's detail log was not kept | No |
| 2 | SQLite | CODDTest (seed 4) | result sets differ (values printed: `x''`, NULL, 1656760873 ...) | the printed result values; neither the query nor the database | No |
| 3 | SQLite | NoREC (seed 3) | "Found a potential bug, please check log for detail" | the message only | No |
| 4 | SQLite | TLP WHERE (seed 2) | row counts differ, 36 vs 34, on view `v0` | both queries; the database header (PRAGMAs) but not the `CREATE` statements | No |
| 5 | SQLite | TLP WHERE (seed 4) | result contents differ; query uses `NOT INDEXED` and an empty `IN ()` | both queries; no `CREATE` statements | No |
| 6 | SQLite | TLP aggregate (seed 5) | bare `AssertionError` at `SQLite3TLPAggregateOracle.java:107`, the oracle's own check that the aggregate of the partitions equals the original | neither query (this oracle prints them only to its local log) | No |
| 7 | SQLite | TLP GROUP BY (seed 5) | result contents differ; predicate `+ (t0.c2 COLLATE BINARY)` | both queries; no `CREATE` statements | No |
| 8 | PostgreSQL | EET (instance 3) | logic bug reported | a `pg_dump` of the database; no log, no triggering statement | No |
| 9 | PostgreSQL | EET (instance 4) | `UPDATE` transformation: original changes 3 rows, transformed 2 | the database dump and the run log; EET's reduction aborted with a core dump, and the triggering statement was not saved | No (and PostgreSQL 20devel is not available here) |

**Result.** All 9 are result-mismatch reports (none is an engine error message), but none can be confirmed or ruled
out from the saved runs: the SQLancer runs kept only the console output, which lacks the failing database's
statements, and the EET runs kept database dumps without the statement that triggered the report. They therefore
stay *reports*, not bugs, in the comparison with the window oracles. This is the same gap as the two unreproduced
DuckDB findings of the window oracles: the table contents behind a finding are not logged.

**Consequence for the evaluation.** Baseline bug counts cannot be stated; only report counts can, as in
`folding_the_window/stats/results/statistics_first_hour.md` (which already counts reports, not confirmed bugs).
Keeping each failing database's statements (and EET's triggering statement) with the run output would make such
reports classifiable in future runs.
