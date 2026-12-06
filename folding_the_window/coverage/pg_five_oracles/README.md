# PostgreSQL five-oracle coverage of nodeWindowAgg.c

Reproduced on PostgreSQL 18.0 built with `--enable-coverage` (`pgcov.sh`), running the five window oracles
(`pgrun.sh`): `--checks 600 --seed 1` each, 3,000 comparisons in total.

Result (`pgrun.log`, `gcov_summary.txt`, `nodeWindowAgg.c.gcov`): **1,060 / 1,257 lines (84.3%)** of nodeWindowAgg.c.
This is higher than the 481 / 1,257 in the earlier report, which had no committed trace. The earlier figure is
not reproduced here and should not be cited without a trace. gcov reports 54 functions in the summary
(counting differs from the earlier 31, so compare line counts, not function counts).
