#!/bin/sh
# Reproduce every number, table and figure for the whole-table and partition classes.
# Needs Python 3.9+ (sqlite3 module). matplotlib is optional (figure only).
# Takes about two minutes. Results are written to results/.
set -e
cd "$(dirname "$0")"
python3 -c "import sqlite3; print('SQLite', sqlite3.sqlite_version)"
python3 validation.py --ablate     # E1: hand-checked cases + rule ablation on them
python3 run_experiments.py all     # E2 and E2 large (seeds 1-5), E2b ablation (seeds 1-10); 3,000 queries per class and seed
python3 triage.py                  # replays every mismatch; the verdicts are recorded in results/triage.json
python3 make_report.py             # results/paper_numbers.json, tab_*.tex, fig_ablation.pdf
python3 validation_rowtie.py --ablate   # row-dependent and tie-sensitive: hand-checked cases
python3 run_rowtie.py all             # their runs and ablation
python3 rowtie_report.py              # their numbers, tables and statistics
