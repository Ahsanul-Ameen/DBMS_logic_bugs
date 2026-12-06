# Oracle cost (SQLite, `--bundled`, `--checks 3000 --seed 1`)

`cost.sh` times each oracle in three modes: setup only (NONE), original query only (Q), full check (FULL).
Raw times are in `cost.tsv`. Runs were 2-3 s each and shared the machine with the PostgreSQL coverage run,
so ratios are rough.

| Oracle | NONE | Q | FULL | FULL / Q |
|---|---|---|---|---|
| WINDOW_FOLD | 2.08 | 2.17 | 2.27 | 1.05 |
| WINDOW_EQUIV | 2.28 | 2.38 | 2.47 | 1.04 |
| WINDOW_PEER | 2.26 | 2.37 | 2.50 | 1.05 |
| WINDOW_FENCE | 1.80 | 1.94 | 2.13 | 1.10 |
| WINDOW_SELFJOIN | 2.32 | 2.38 | 3.28 | 1.38 |
