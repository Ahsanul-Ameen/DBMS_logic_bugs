# Replay corpus (G1)

Known, fixed window bugs that the oracles are replayed against in G5. Every case in `cases\` was run on the
listed releases before being accepted; the raw output is in `verification_duckdb.txt`.

Engines are in `engines\duckdb\<version>\duckdb.exe` (official command-line releases from GitHub).
The 12 SQLite releases (3.39.4 … 3.53.4) are in `..\..\db_research_windows\round5\sqlv\`.

## Accepted replay targets

| Case | Bug | Wrong result reproduces on | Correct on | Kind |
|---|---|---|---|---|
| `duckdb_2831_filter_ignored.sql` | DuckDB #2831: `FILTER` on a window aggregate is ignored | 0.3.1 | 1.1.3, 1.2.0, 1.5.5 | wrong result |
| `duckdb_F2_dup_partition.sql` | DuckDB #24629 (CoevoDB F2): `PARTITION BY a, a` is merged with `PARTITION BY a, b` | 1.5.5 | 1.1.3, 1.2.0 | wrong result |
| `duckdb_F10_3_inverted_frame_count.sql` | CoevoDB F10 (3): `COUNT(*)` over an empty `ROWS` frame is negative | 1.1.3, 1.2.0, 1.5.5 | — (0.3.1 returns NULL) | wrong result |
| `duckdb_F10_1_…crash.sql`, `duckdb_F10_2_…internal.sql` | CoevoDB F10 (1), (2): `ntile(n ORDER BY x)` over a frame without the current row | 1.2.0 and 1.5.5 crash or raise an INTERNAL error | 1.1.3 rejects the syntax | crash / internal error |
| `duckdb_F10_4_ordered_arg_row_number.sql` | CoevoDB F10 (4): `row_number(ORDER BY v)` returns 0 | 1.5.5 (1.2.0 returns 1) | — | wrong result, DuckDB-only syntax |

Notes

- **F2: the expected values in the CoevoDB file are wrong for one column.** The file says both columns should be
  30. `SUM(v) OVER (PARTITION BY a, b)` is correctly 10 and 20; only `PARTITION BY a, a` must be 30 and 30.
  DuckDB 1.1.3 and 1.2.0 return exactly that; 1.5.5 returns 10 and 20 for `PARTITION BY a, a`.
- **F10 (3) is older than the collection states.** The negative counts already appear on 1.1.3 and 1.2.0,
  not only on 1.5.x.
- F10 (1), (2) and (4) use `fn(arg ORDER BY x) OVER (…)`, which only DuckDB accepts. Our oracles generate
  standard SQL, so these three are outside their reach; they are kept as crash targets for the control run.

## Not accepted

| Bug | Why |
|---|---|
| DuckDB #16098: `RANGE BETWEEN 1 FOLLOWING AND 1 FOLLOWING` returns a row it should not (1.2.0) | The reporter's data file is not public. `duckdb_16098_range_following.sql` rebuilds the same query on synthetic data (unique customer–year rows, missing years); 1.1.3, 1.2.0 and 1.5.5 all return 0 differences, also for five other data shapes. Not reproduced, so not a replay target. |
| The two SQLite window bugs the NoREC paper mentions | SQLancer's public bug list (`sources\sqlancer_bugs.json`, 499 bugs) has 7 SQLite reports from the NoREC period (Aug–Dec 2019) whose test case uses a window function. All 7 are crashes, assertion failures or an error message; none is a wrong result. An oracle that compares results cannot replay a crash, and SQLite 3.29–3.31 has no ready-made Windows package. Listed in `sqlite_norec_period_window_bugs.txt`. |

## SQLite across releases (approach E)

`..\..\db_research_windows\results_local\E_results.txt`: 400 cases (4,800 queries) on each of the 12 releases.
No query changes its result or its error status between releases. The fenced and unfenced forms of a
query differ in 99 pairs on every release, so SQLite's push-down behaviour is the same from 3.39.4 to 3.53.4.

## Sources

- https://github.com/duckdb/duckdb/issues/2831
- https://github.com/duckdb/duckdb/issues/16098
- https://github.com/guaiyoui/co-logic-bugs (unreviewed collection; used only as replay targets)
- https://github.com/sqlancer/bugs (bugs.json)
