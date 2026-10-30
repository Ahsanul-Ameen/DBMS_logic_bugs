# Coverage of the code that differs between Q and Q' (PostgreSQL, measured on Linux)

PostgreSQL 20devel master 03985e1e52672c70297b38a3c658fefb6faa57cf (2026-10-05T13:42:13+13:00), built with `gcc -O0 --coverage` (GCC 15.3.1); measured by `coverage/coverage.sh postgres`.
Numbers are executed source lines of `src/backend`. Noise is the number of lines that differ between two runs of the
setup alone; differences below it mean nothing.

| Oracle | Setup | Q adds | Q' adds | Only Q | Only Q' | Only Q, in window code | Only Q', in window code | Noise |
|---|---|---|---|---|---|---|---|---|
| FOLD | 96,285 | 1,919 | 579 | 1,846 | 1,715 | 38 | 2 | 45 |
| EQUIV | 84,485 | 4,894 | 5,314 | 160 | 590 | 115 | 40 | 14 |
| PEER | 85,621 | 5,318 | 5,497 | 17 | 204 | 0 | 0 | 32 |
| FENCE | 86,125 | 6,484 | 7,149 | 361 | 1,029 | 0 | 11 | 20 |
| SELFJOIN | 86,295 | 3,719 | 3,664 | 2,022 | 1,986 | 930 | 0 | 34 |

Window code: nodeWindowAgg.c + windowfuncs.c.

## Where the differing lines are (source file and number of lines)

| Oracle | Lines only Q reaches | Lines only Q' reaches | Noise lines |
|---|---|---|---|
| FOLD | allpaths.c 235, ruleutils.c 153, matview.c 104, numeric.c 77, createas.c 77, subselect.c 73 | nodeGather.c 116, predtest.c 81, createplan.c 80, extended_stats.c 69, planner.c 68, varbit.c 54 | bufmgr.c 10, parallel.c 9, lock.c 8, lwlock.c 6, heapam_visibility.c 3, shm_mq.c 3 |
| EQUIV | windowfuncs.c 70, nodeWindowAgg.c 45, fmgr.c 16, numeric.c 10, lwlock.c 8, int8.c 5 | numeric.c 124, parse_expr.c 81, gram.y 62, clauses.c 38, planner.c 36, nodeWindowAgg.c 33 | method_worker.c 9, pg_rusage.c 2, xlog.c 1, lsyscache.c 1, pgstat_backend.c 1 |
| PEER | lwlock.c 8, setrefs.c 4, selfuncs.c 2, nodeFuncs.c 2, varchar.c 1 | pathkeys.c 42, parse_target.c 31, selfuncs.c 31, parse_relation.c 18, planner.c 16, lwlock.c 12 | s_lock.c 12, lwlock.c 12, pruneheap.c 2, nodeFuncs.c 2, pgstat_shmem.c 1, dshash.c 1 |
| FENCE | allpaths.c 135, clauses.c 49, parse_target.c 31, lsyscache.c 26, setrefs.c 21, selfuncs.c 21 | createas.c 61, regcomp.c 50, createplan.c 45, like_support.c 43, regc_lex.c 42, dsa.c 40 | bufmgr.c 14, pg_rusage.c 4, xlog.c 2 |
| SELFJOIN | nodeWindowAgg.c 851, planner.c 150, tuplestore.c 102, selfuncs.c 86, windowfuncs.c 79, costsize.c 71 | extended_stats.c 173, subselect.c 165, mcv.c 145, nodeSubplan.c 125, execExprInterp.c 112, planagg.c 97 | lwlock.c 21, bufmgr.c 6, heapam_visibility.c 3, pg_rusage.c 2, xlog.c 2 |
