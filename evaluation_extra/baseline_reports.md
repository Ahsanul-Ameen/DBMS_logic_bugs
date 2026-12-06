# Baseline reports

The 9 baseline reports (7 SQLancer, 2 EET) are classified in
`folding_the_window/results/baseline_classification.md` (PR #11): 6 false alarms with documented SQLite causes,
1 DuckDB internal error (the message of the fixed issue #25713), 2 EET reports that cannot be checked because their
triggering statements were not saved, and 0 confirmed bugs. The SQLite reports are replayed by
`folding_the_window/investigations/baseline_triage/replay_sqlite_reports.py`.
