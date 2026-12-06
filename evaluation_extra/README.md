# Extra evaluation (Phase 5)

Items from the Phase 4 plan that the saved campaign data can answer without new server runs.

| File | What |
|---|---|
| `throughput.py`, `throughput.md`, `tab_throughput.tex` | comparison overhead: comparisons per second for each window oracle and engine, campaign vs control |
| `baseline_reports.md` | pointer to the classification of the 9 baseline reports in `folding_the_window/results/baseline_classification.md` |

Not measured here: the runtime cost planned in Phase 2 for the SQLancer oracles (original query, helper and
transformed query against the original alone; the SQLite prototype measures it: 2.0 to 3.6 times), equal-time (24 h)
baseline runs, the baselines' throughput (their logs record reports only), and unique query plans of the SQLancer oracles.
