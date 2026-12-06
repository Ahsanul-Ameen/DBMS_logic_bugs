# Extra evaluation (Phase 5)

Items from the Phase 4 plan that the saved campaign data can answer without new server runs.

| File | What |
|---|---|
| `throughput.py`, `throughput.md`, `tab_throughput.tex` | runtime cost: comparisons per second for each window oracle and engine, campaign vs control |
| `baseline_reports.md` | classification of the 9 baseline reports (7 SQLancer, 2 EET): what each is and why none can be replayed from the saved runs |

Not possible from the saved data: equal-time (24 h) baseline runs, the baselines' throughput (their logs record
reports only), unique query plans of the SQLancer oracles, and replaying the two DuckDB findings whose table contents
were not logged.
