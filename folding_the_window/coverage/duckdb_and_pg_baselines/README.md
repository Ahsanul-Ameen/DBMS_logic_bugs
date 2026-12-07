# RQ3: window-operator coverage and PostgreSQL validation

Raya Jahan's runs (PR #9). Coverage of the main window operator of PostgreSQL 18.0
(`nodeWindowAgg.c`, 1,257 lines, 31 functions) and DuckDB v2.1.0-alpha58374 (`physical_window.cpp`,
695 lines, 67 functions), for the five window oracles and for SQLancer's TLP and NoREC.

| Engine | Five window oracles (3,000 comparisons) | TLP | NoREC |
|---|---|---|---|
| PostgreSQL 18.0, `nodeWindowAgg.c` | 1,060 / 1,257 lines (84.3%), rerun in `../pg_five_oracles/` | 0 (1 h, 60,294 queries) | 0 (1 h, 49,030 queries) |
| DuckDB v2.1.0-alpha, `physical_window.cpp` | 570 / 695 lines (82.0%), 58 / 67 functions | 0 (10 min) | 0 (10 min) |

The DuckDB table per oracle is in `summary_duckdb_rq3.md`. The PostgreSQL value of the five window oracles
comes from the rerun in `../pg_five_oracles/`, whose trace is committed. The first run reported 481 / 1,257
lines (38.3%) and 17 / 31 functions, but its trace was not saved, so that figure is not used.

## Files

| File | Content |
|---|---|
| `window_*.info` | lcov traces filtered to the window files: DuckDB per oracle, the five merged (`WINDOW_ALL5`), TLP (`QUERY_PARTITIONING`), NoREC; PostgreSQL TLP and NoREC (`window_pg_*.info`) |
| `cov_duckdb_*.stats.txt` | oracle counters of the DuckDB runs (600 comparisons each, seed 1) |
| `run_pg_tlp_tail.log`, `run_pg_norec_tail.log` | last lines of the PostgreSQL baseline runs |
| `run_duckdb_coverage.sh`, `summarize_duckdb_cov.py` | the DuckDB runs and the summary table; paths can be set with `COV_DIR`, `JAR`, `RUN_SH`, `RES_DIR` (and `RESULTS_DIR`, `STATS_DIR` for the summary) |
| `../../investigations/pg_validation/validate_pg_findings.py` | replays the 300 designed-table fence cases from `runs24/` on PostgreSQL master and 16.15, prints one `EXPLAIN`, and runs the float4/float8 `SUM` check; psql paths and ports can be set with `PG_MASTER_PSQL`, `PG_MASTER_PORT`, `PG_1615_PSQL`, `PG_1615_PORT` |

## Checking the numbers

The DuckDB numbers and the PostgreSQL baseline zeros follow from the committed traces
(`lcov --list window_<name>.info --ignore-errors inconsistent,corrupt`). The PostgreSQL value of the five
window oracles follows from `../pg_five_oracles/nodeWindowAgg.c.gcov`. Not in this repository: the unfiltered
traces (`full_*.info`), from which the overall engine percentages come. These are as reported by the runs and
cannot be recomputed from the repository.

`validate_pg_findings.py` compares the text that psql prints for the two queries, so a case also
counts as reproduced when only the printed form of a value differs. The 300 reproduced cases were
not checked one by one for this.

The DuckDB TLP and NoREC runs stopped after 6 to 10 minutes on a SQLancer assertion in
`DuckDBSchema.getColumnType` (collated types such as `VARCHAR('NOCASE')`, new in v2.1.0-alpha).
`--seed 42` stalls while SQLancer generates the DuckDB database, so all DuckDB runs use `--seed 1`.
