# Window-function folding oracle: all four window classes (SQLite)

Noshin's part of the Phase 2 plan. Python 3 + `sqlite3`; `matplotlib` only for the figure.

```
./run_all.sh     # reproduces every number, table and figure below in about a minute
```
(Run without `python3 -I`: the scripts import `oracle.py` from their own folder.)

## Files
| File | Purpose |
|---|---|
| `oracle.py` | fold rules, comparison, random database + query generator, rule switches (`Flags`), plan/instruction counts |
| `validation.py` | E1: hand-written validation set (answers derived by hand from the 8-row table in the file) |
| `run_experiments.py` | E2 (small tables) and E2 large tables with seeds 1-5; E2b rule ablation with seeds 1-10; 3,000 queries per class and seed |
| `triage.py` | replays every mismatch and tests the "second window changes the answer" hypothesis |
| `make_report.py` | writes `results/paper_numbers.json`, `results/tab_e2.tex`, `tab_ablation.tex`, `tab_plans.tex`, `results/fig_ablation.pdf/.png` |
| `results/triage.json` | the manual triage record (8 mismatches, 1 root cause) |
| `results/repro_two_windows_collation.sql` | minimal repro of the candidate SQLite bug |
| `results/*_mismatches.jsonl` | every mismatch with its full DB script. `ablation_mismatches.jsonl` (24 MB of deliberate naive-rule false alarms) is git-ignored; `./run_all.sh` recreates it. `ablation_correct_mismatches.jsonl` holds the ablation's mismatches with all rules on |
| `paper/` | draft paper text for this part (see `paper/README.md`) |

## Rules
Q = `SELECT k, <expr with window W> FROM t [WHERE phi]`; H evaluates W with the **same WHERE**; Q' replaces W by H's values; rows are matched on the unique key `k`.
* **Whole table** (`OVER ()`, or `ORDER BY` with an `UNBOUNDED..UNBOUNDED` frame): one typed literal.
* **Partition** (`PARTITION BY` columns or expressions, optional `ORDER BY` + full frame): `CASE WHEN (p) IS v ... ELSE NULL END`, one arm per partition H returned.
* **Rule 1:** helper keeps Q's WHERE. **Rule 2:** `IS`, not `=`, so NULL partitions match. **Rule 4:** floats folded with `repr()` (exact round trip; 0 mismatches on 200,000 random doubles). Floats compared with tolerance `1e-12 * (1 + sum|numeric values|)`; the bound is justified in `oracle.py`.
* **Rule 5 (collation):** in SQLite a window `MIN/MAX` result has no collation, so the folded text literal must *not* get `COLLATE`. Adding it is a false alarm. This is SQLite-specific; PostgreSQL derives collation through aggregates, so a port has to re-check it.
* **Rule 5b (safety condition):** `MIN/MAX` over a non-BINARY text column returns *some* value among those equal under the collation, so the query is dropped if the extreme value has byte-different ties.
* Out of scope: joins, grouping, DISTINCT, LIMIT and subqueries. Offset `RANGE`, `GROUPS` and `NTILE` were out of scope in Phase 2; they are now covered by the row-dependent and tie-sensitive classes (below).
* **Rule numbers in the paper.** The paper numbers the rules R1–R12. This prototype's rules map to them as follows: rule 1 = R1, rule 2 = R2, rule 4 (exact floats) = R3, tiebreaker = R4, rule 5b (text tie check) = R6, rule 5 (collation) = R7. Rows are matched on the key `k`, so there is no R5; R8–R12 belong to the SQLancer oracles.

## Results (SQLite 3.45.3 via Python 3.12; E2 seeds 1-5, ablation seeds 1-10)
**E1 validation:** whole table 15/15, partition 15/15, collation case 1/1, safety case 1/1. The DBMS answer equals the hand answer in all 32 cases and Q' = Q. Cases that fail when a rule is switched off: rule 1 -> WT06, WT12, PT07; rule 2 -> 14 of 15 partition cases; rule 4 -> WT04; rule 5 -> CL01; rule 5b -> SC01.

**E2 false-alarm gate (correct rules):**

| Tables | Class | Queries | Compared | Dropped (rule 5b) | False alarms | 95% upper bound |
|---|---|---|---|---|---|---|
| 0-40 rows | whole | 15,000 | 14,849 | 151 | 0 | 0.020% |
| 0-40 rows | partition | 15,000 | 14,332 | 668 | 0 | 0.021% |
| up to 300 rows | whole | 15,000 | 14,859 | 141 | 0 | 0.020% |
| up to 300 rows | partition | 15,000 | 13,842 | 1,158 | 0 | 0.022% |

Four mismatches also appeared (all partition class). All four were triaged by hand and share one root cause, a candidate SQLite bug (below), so none is a false alarm. No float result ever needed the tolerance (none of about 532,000 compared float cells differed at all).

**Ablation (false alarms summed over 10 seeds x 3,000 queries; collation-bug cases removed):**

| Rule switched off | Whole | Partition |
|---|---|---|
| none (correct rules) | 0 | 0 |
| 1: helper ignores WHERE | 7,960 | 5,275 |
| 2: partition match with `=` | n/a | 10,730 |
| 4: floats rounded to 6 digits | 549 | 388 |
| 5: COLLATE added to text literal | 84 | 109 |
| 5b: no text tie check | 8 | 26 |
| tolerance off (bit-exact) | 0 | 0 |

The rule-off runs regenerate the same queries as the triaged collation-bug cases (same class, seed and SQL); `make_report.py` counts those copies as the DBMS bug, not as false alarms, and writes `dbms_candidate` and `false_alarms` next to the raw `mismatch` count in every row of `ablation_summary.json`. Statistics scripts should use `false_alarms`. 10 seeds are used because with 5 per group the Mann-Whitney U test cannot reach p < 0.05 after Holm correction over 9 comparisons.

With 10 seeds (two-sided Mann-Whitney U against all rules on, exact p-values, Holm over the 9 comparisons): rules 1, 4 and 5 (both classes) and rule 2 (partition) give A12 = 1.00 and p = 9.7e-5; rule 5b gives A12 = 0.95 and p = 2.4e-4 for partition queries, and A12 = 0.70 and p = 0.087 for whole-table queries, which is not significant (8 false alarms over 10 seeds, 6 seeds with none).

**Execution paths (RQ3 metric, small tables):** every original query Q is planned with a window subquery or co-routine (100%); no folded query Q' is (0%). Mean unique plans per run: Q 30 (whole) / 35 (partition), Q' 8 / 8. Mean VDBE instructions per query: Q 82 / 110, Q' 17 / 38.

**Cost:** Q + H + Q' takes about 2.3x (whole) and 2.8x (partition) the time of Q alone, in-memory tiny tables. Large tables: 2.0x and 2.8x.

## The candidate bug (8 mismatches, 1 root cause)
`results/repro_two_windows_collation.sql`. A window `MAX(a)` (column `a` BINARY) is compared with a column `c` (NOCASE) holding `'B '` while `a` holds `'b '`. The comparison should use `c`'s collation and return 1; plain aggregate and single-window versions do. When the query has **two windows with different definitions**, it returns 0. Seen on SQLite 3.43.2, 3.45.3 and 3.53.3. In all 8 mismatches (4 in E2, 4 in the ablation with all rules on; whole-table and partition queries) the window's text column and the compared column had different collations (BINARY, NOCASE or RTRIM on either side). The 39 mismatches of the row-dependent and tie-sensitive runs (below) show the precise trigger: the later window's result, used directly as the left operand of the comparison, is compared with BINARY instead of the column's collation (it happens even when both columns are RTRIM); `column = window` and single-window queries are correct.

Status of the search for an existing report (6 Dec 2026): no SQLite forum post describes this case. The closest earlier report is ticket 9ece23d2ca (2019, closed), fixed by check-in 62742fd264; its tests cover a plain column losing its collation when a window function is present, not a window result taking the wrong collation when two differently defined windows are present. The case still reproduces on 3.55.0 (trunk 2026-10-28, sqlite.org/fiddle). Not posted yet; a draft is in `results/sqlite_bug_report_draft.md`.

## Row-dependent and tie-sensitive classes (added 6 Dec 2026)

Same prototype, extended with the two classes of the Phase 2 plan (`kind="row"` / `kind="tie"` in `oracle.py`).
* **Fold:** the helper returns `(k, W)` for every row; Q' looks the value up by the unique key: `CASE k WHEN k1 THEN v1 ... END`.
* **Row-dependent** windows are determined even when `ORDER BY` has ties: `RANK`, `DENSE_RANK`, `PERCENT_RANK`, `CUME_DIST`, aggregates over the default, `RANGE` (also with offsets) or `GROUPS` frames, and order-dependent functions ordered by the key.
* **Tie-sensitive** windows depend on the order of tied rows: `ROW_NUMBER`, `NTILE`, `LAG`, `LEAD`, `FIRST_VALUE`, `LAST_VALUE`, `NTH_VALUE`, aggregates over `ROWS` frames. **Tiebreaker rule:** the key `k` is appended to `ORDER BY` in both Q and the helper (the team's R4).
* Files: `validation_rowtie.py` (15 + 15 hand-checked cases), `run_rowtie.py` (runs), `rowtie_report.py` (numbers, tables, statistics with the team's `mwu.py`).

**Validation:** row-dependent 15/15, tie-sensitive 15/15 (DBMS answer = hand answer, and Q' = Q). With a rule off, the WHERE rule fails RD13 and TS12, rounded floats fail RD07; without the tiebreaker the hand-checked folds still agree (SQLite evaluates ties in the same order in both queries on this table) but TS06's answer changes.

**All rules on:** 59,377 comparisons (5 seeds x 3,000 per class, small and large tables), **0 false alarms**. 26 mismatches (33 distinct queries) are all the SQLite collation bug RC1, triaged in `results/triage.json` (`rowtie_mismatches`).

**Ablation (10 seeds x 3,000, false alarms after removing RC1):**

| Rule switched off | Row-dependent | Tie-sensitive |
|---|---|---|
| none (all rules on) | 0 | 0 |
| 1: helper ignores WHERE | 6,347 | 7,642 |
| 4: floats rounded to 6 digits | 878 | 166 |
| 5: COLLATE added to text literal | 27 | 2 |
| 5b: no text tie check | 5 | 1 |
| tiebreaker off | n/a | 1,117 |

Mann-Whitney U against all rules on (exact, Holm over 9 comparisons, `results/statistics_rowtie_ablation.md`): significant (Holm p < 0.001, A12 >= 0.95) for the WHERE rule and exact floats in both classes, the collation rule for row-dependent windows and the tiebreaker; not significant for the text tie check (both classes) and the collation rule for tie-sensitive windows, which are too rare at this sample size. 198 of 200 sampled tiebreaker-off mismatches disappear when the tiebreaker is switched back on; the other 2 are RC1, so at most about 1% of that count is the DBMS bug.

**SQLite version.** All counts in this README come from SQLite 3.45.3 (Python 3.12's `sqlite3`). Counts that depend on query plans and on the order of tied rows can shift slightly with the version: a rerun with SQLite 3.53.4 gives 1,116 instead of 1,117 false alarms for tiebreaker off (one seed 127 instead of 128). Operation counts, unique plans and runtime ratios also change with the version.

**Cost:** Q + H + Q' takes 2.6x / 2.6x (row / tie, small tables) and 3.6x / 3.4x (large tables) the time of Q alone.

## Limitations (state these in the paper)
* SQLite only. PostgreSQL (Raya) needs `psycopg`, a literal-rendering dialect, no `TOTAL` (SQLite-only), and a re-check of rule 5.
* SQLite has no exact DECIMAL type, so "exact decimals" are REAL here; the DECIMAL rule needs PostgreSQL `numeric`.
* The float tolerance was never exercised on SQLite; it is a precaution, and PostgreSQL results will show whether it is needed.
* Tables have up to 300 rows; the generator uses single-key tables with 6 columns, and fixed lists of 10 WHERE clauses, 8 partition keys and 13 numeric + 10 text expression templates.
* Rule 5b is conservative: it drops a query whenever the extreme text value has byte-different ties (4.5% of partition queries on small tables, 7.7% on large ones; about 1% of whole-table queries).
* H runs the same window code as Q, so a window bug that affects H and Q in the same way goes unnoticed.
* The comparison with TLP, NoREC and CODDTest (RQ3) needs SQLancer and is Ahsanul's part; nothing here measures it.
