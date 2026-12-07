# Folding the Window: report

Test oracles for logic bugs in SQL window functions, built into SQLancer for SQLite, PostgreSQL and
DuckDB, and evaluated in a 24-hour campaign on the development versions of the three engines. This report
follows the goals of the proposal (G1–G6) and answers its research questions (RQ1–RQ3).

| | |
|---|---|
| Engines of the campaign | SQLite 3.54.0 trunk `252c0b7bf5a727d2` (2026-10-04); PostgreSQL 20devel master `03985e1e` (2026-10-05); DuckDB main `fc2df0ff53` (v1.5.5-13707, 2026-10-04) |
| Machine | Linux server, 48 hardware threads, at most 16 runs at a time |
| Campaign | 5 oracles × 5 seeds × 3 engines × 24 hours (1,800 run-hours), 4–25 October 2026, plus a control and baselines (1,910 run-hours in all) |
| Code | `sqlancer_changes/` on top of SQLancer `d8e6b158`; setup in `README.md` |

## Summary

- **Five oracles are implemented** for all three engines: folding (CODDTest's constant folding extended to
  window functions) and four oracles that change the window itself (equivalences, peer groups, fence,
  self-join).
- **The oracles are sound in practice.** 0 false alarms in the gates (3,000 comparisons per engine), and a
  control of 53.5 million comparisons with nothing compared reported 0 mismatches. Switching a soundness rule
  off brings up to 147 false alarms in 3,000 comparisons.
- **The campaign made 1,281,484,540 comparisons.** All mismatches but 8 in DuckDB were traced to an
  engine behaviour; those 8 could not be reproduced.
- **One bug not reported before:** in DuckDB a `RANGE … 0 PRECEDING` frame sometimes splits tied rows, so
  the same query gives different answers. It stayed intermittent after DuckDB's fix of July 2026 (#23664): in
  release 1.5.5 on Windows (75 of 1,000 runs) and in the development version of 23 October on Linux (25 of
  1,000). Release 2.0.0 and the development version of 30 October no longer show it, so it was not filed.
  Found by folding and by the fence oracle.
- **One PostgreSQL regression found independently:** `to_char(1, '9.')` returns text with a zero byte on
  master. Folding found it on 9–12 October; it was reported by someone else on 18 October (bug #19771) and
  fixed on 20 October.
- **One SQLite bug not reported before, found by the Python prototype** (`../whole_partition_oracle/`, not
  by the SQLancer oracles): with two differently defined windows, a window result compared with a text column
  is compared with `BINARY` instead of the column's collation (3.43.2, 3.45.3, 3.53.3 and trunk 3.55.0). Not
  posted yet.
- **Known behaviours found again:** DuckDB's −0.0 sign loss (#25417) and filter push-down below a window in
  all three engines. On old DuckDB releases the oracles re-found three known window bugs, each within 9
  seconds in at least two of three seeds.
- **Limits:** two bugs not reported before (DuckDB here, SQLite in the prototype), against 45 for CODDTest and
  66 for EET in their papers; two DuckDB findings could not be reproduced; none of the baselines' 9 reports is a
  confirmed bug (`results/baseline_classification.md`).

## G1 Setup, soundness rules, replay corpus

- **Setup.** SQLancer at commit `d8e6b158` with 22 new or changed files (`sqlancer_changes/`). The engines are
  built from source; JDK 21 and Maven 3.9.
- **Soundness rules.** 12 rules (R1–R12), each with its condition, reason and validation, in
  `G1_soundness_rules.md`. R1–R8 make folding sound (same input, NULL-safe matching, exact literals,
  tiebreakers only where needed, row identity, equal-but-different values, collation, inexact numbers);
  R9–R12 make the window-changing oracles sound.
- **Replay corpus.** `replay/CORPUS.md` lists the known window bugs used for replay. DuckDB #16098 does not
  reproduce without the reporter's data, and the SQLite window bugs of the NoREC paper are crashes, not
  wrong results, so neither is in the replay.

## G2 and G3 Folding oracle, with the gate

Folding runs a helper query that computes the window value of every row, writes those values into the
query as literals (Q′), and compares Q and Q′:

```
Q  : SELECT key FROM (SELECT key, W AS w FROM T WHERE pred) s WHERE s.w op c
Q' : SELECT key FROM T WHERE (pred) AND ((CASE WHEN key IS k1 THEN v1 ... END) op c)
```

Two of the three helper forms do not run window code at all (a plain aggregate for `OVER ()`, a `GROUP BY`
for `PARTITION BY`); the third is the window keyed by row.

**Gate** (proposal: 0 false alarms in 3,000 comparisons, seed 2026):

| Engine | Comparisons | False alarms | 95% upper bound on the rate |
|---|---|---|---|
| SQLite 3.49.1 (release) | 3,000 | 0 | 0.10% |
| PostgreSQL 16.15 (release), first run | 3,000 | 17 | — |
| PostgreSQL 16.15, after the fix | 3,000 | 0 | 0.10% |
| SQLite trunk, PostgreSQL master, DuckDB main (the campaign's builds) | 3,000 each | 0 | 0.10% |

The 17 false alarms had one cause (a column type `serial` that is not a type name) and led to part of rule
R3.

**What each rule prevents** (rule switched off, 3,000 comparisons, same seed):

| Rule switched off | SQLite | PostgreSQL |
|---|---|---|
| R1 helper reuses `WHERE` | 89 | 15 |
| R2 NULL-safe matching | 147 | 30 |
| R7 same collation on both sides | 0 | 5 |

Two rules were extended during the campaign, after false alarms that the gate had not shown; the tables
below are from runs after the fixes.

- **R8 (7 October):** 8 false alarms in 1,023,865 PostgreSQL comparisons, a `float4` `SUM` added in another
  order. A relative tolerance is not sound when large values cancel; the difference is now bounded by the
  rounding error of the summation, 2 · n · u · Σ|x|.
- **R3 (4 and 12 October):** SQLite text with bytes that are not valid text, and PostgreSQL text with a zero
  byte (the `to_char` regression), have no exact literal. Such values are now written from their raw bytes,
  or the table is not folded.

## G4 Window-changing oracles

| Oracle | What Q′ is | SQLancer option |
|---|---|---|
| Equivalences | a different window with the same value (23 equivalences) | `WINDOW_EQUIV` |
| Peer groups | the same function with a tiebreaker or over re-sorted input, compared per group of tied rows | `WINDOW_PEER` |
| Fence | the window result saved to a real table, then filtered | `WINDOW_FENCE` |
| Self-join | the window rewritten as a correlated subquery (Bača, PVLDB 2024), 11 function shapes | `WINDOW_SELFJOIN` |

- **Peer groups keep tied rows in the test.** In the first run the per-row results differed in 5,196 of
  27,149 comparisons on SQLite, while the per-group comparison reported 0 mismatches (rule R10).
- **The fence oracle needs designed data.** Random tables almost never hold partition values that are equal
  but distinguishable, so the oracle also builds a small table that does (1 and 1.0, 'a' and 'A', 0.0 and
  −0.0).
- **Three equivalences were written from bug reports** (DuckDB #2831, #24629 and the empty frame); their
  replay detections are therefore not independent evidence.

## G5 Evaluation

### The 24-hour campaign

Comparisons and mismatches per engine and oracle (`results/campaign24_c24.md`):

| Engine | Fold | Equivalences | Peer groups | Fence | Self-join |
|---|---|---|---|---|---|
| SQLite | 232,613,895 / 0 | 238,383,043 / 0 | 233,417,620 / 0 | 297,539,876 / 16,745,852 | 199,439,662 / 0 |
| PostgreSQL | 5,156,486 / 16 | 6,762,068 / 0 | 6,766,707 / 0 | 5,583,340 / 350,475 | 8,375,176 / 0 |
| DuckDB | 9,964,843 / 5 | 11,117,802 / 156 | 6,646,080 / 0 | 6,027,102 / 420,211 | 13,690,840 / 2,405 |

### What the mismatches are

| Engine | Oracle | Mismatches | Cause | Status |
|---|---|---|---|---|
| DuckDB | Fold, fence | 6 (4 + 2) | `RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING` sometimes ends the frame at the current row instead of its last peer; the same query gives two answers | **Not reported before; not filed.** Same symptom as #23664, fixed in July 2026; not seen in 2.0.0 or main of 30 October (table below) |
| PostgreSQL | Fold | 16 | `to_char(number, format)` with a format ending in a decimal point returns a zero byte (master only; 18.6 is correct) | Found 9–12 October; reported by someone else on 18 October (bug #19771), fixed on 20 October |
| DuckDB | Self-join, equivalences | 2,398 + 156 | −0.0 loses its sign after a sort, so `length(CAST(x AS VARCHAR))` changes inside a window | Known (#25417) |
| SQLite, PostgreSQL, DuckDB | Fence | 16,745,852 / 350,475 / 420,209 | a filter that tells equal partition values apart (1 and 1.0; 'a' and 'A'; 0.0 and −0.0) is pushed below the window | Known; PostgreSQL accepts it by design. Almost all from the designed table |
| DuckDB | Fold | 1 | `INTERNAL Error: Attempted to access index 0 within vector of size 0` in the folded query | Not reproduced (the table contents are not logged); the same message as the fixed race #25713 |
| DuckDB | Self-join | 7 | `DENSE_RANK` lower by 1 than the self-join reference | Not reproduced; cause open |

The DuckDB bug, as a three-row reproducer: `COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0
PRECEDING)`, plain and with `EXCLUDE TIES`. Wrong answers per run, default threads, a new database per run:

| DuckDB | Platform | Plain | `EXCLUDE TIES` |
|---|---|---|---|
| 1.5.5 | Windows laptop (12 cores) | not run | 75 / 1,000 |
| 1.5.6 (Python, 6 October) | Windows laptop | not run | 13 / 60 |
| 1.5.5, 1.5.6 | Linux server (48 threads) | 0 / 1,000 each | 0 / 1,000 each |
| main of 4 October | Linux server | 5 / 1,000 | 2 / 1,000 |
| main of 23 October | Linux server | 25 / 1,000; 30 / 1,000 on 30 October | 41 / 1,000; 26 / 1,000 on 30 October |
| 2.0.0 (20 October) | Windows laptop | 0 / 1,000 | 0 / 1,000 |
| 2.0.0 (20 October) | Linux server | 0 / 1,000 | 0 / 1,000 |
| main of 30 October | Linux server | 0 / 1,000 | 0 / 1,000 |

Whether the bug shows depends on the version and the platform, as an effect of timing would; the cause was not
investigated. A clean run does not prove it is gone. The commit that removed it was not identified, and main of
30 October was not run on Windows. The report drafted for DuckDB is kept in
`investigations/duckdb_range0_report.md`.

### Control

The same queries as the campaign, 1 hour per oracle, engine and seed, with nothing compared
(`results/campaign24_k24.md`): 53,537,061 comparisons, **0 mismatches**. Every finding above therefore needs
the comparison; running the generated queries alone does not show it.

### Baselines

| Baseline | Setting | Reports |
|---|---|---|
| NoREC, TLP (SQLite, PostgreSQL, DuckDB); CODDTest (SQLite) | the campaign's builds, 5 seeds × 1 h each (`results/campaign24_b24.md`) | 7 oracle reports: SQLite TLP 4, NoREC 1, CODDTest 1; DuckDB NoREC 1; PostgreSQL none |
| EET (OSDI 2024), commit `d19f0ce` | SQLite trunk and PostgreSQL master, 5 instances × 1 h (`results/eet_baseline.md`) | SQLite 0 logic bugs; PostgreSQL 2 |

None of the 9 reports is a confirmed bug (`results/baseline_classification.md`): 6 are false alarms with
documented SQLite causes, 1 is a DuckDB internal error with the message of a fixed issue, and the 2 EET reports
cannot be checked because their statements were not saved. The baselines ran 1 hour per seed against the campaign's 24, so they
are a check that the setting works, not an equal-time comparison. On SQLite EET stopped 6,768 times at an
error it does not expect and was restarted each time, so it tested less than its hours suggest.

### Replay of known bugs

On old DuckDB releases, 3 seeds × 30 s per oracle (`results/replay_linux.md`):

| Known bug | Release | Detected by | Seeds | First finding (s) |
|---|---|---|---|---|
| `COUNT(*)` over an empty `ROWS` frame is negative (CoevoDB F10 (3)) | 1.1.3, 1.2.0, 1.5.5 | equivalences; self-join | 3 of 3 | 0–5; 1–9 |
| `PARTITION BY a, a` confused with `PARTITION BY a, b` (#24629) | 1.5.5 | equivalences | 2 of 3 | 0, 2 |
| filter push-down for 0.0 and −0.0 | 1.5.5 | fence | 3 of 3 | 0 |

NoREC, TLP and the control reported nothing on the same release. The self-join detection of the empty
frame is independent evidence; the equivalence detections are not (see G4).

### Coverage of the code that differs between Q and Q′

Measured with gcov: every oracle runs the same seed with only Q, only Q′, or neither, and the executed lines
are compared (`results/coverage_sqlite_linux.md`, `results/coverage_postgres.md`).

| Oracle | SQLite: lines only Q / only Q′ reaches (in `window.c`) | PostgreSQL: lines only Q / only Q′ reaches (in window code) |
|---|---|---|
| Fold | 214 / 8 (0 / 0) | 1,846 / 1,715 (38 / 2) |
| Equivalences | 92 / 168 (66 / 99) | 160 / 590 (115 / 40) |
| Peer groups | 0 / 95 (0 / 0) | 17 / 204 (0 / 0) |
| Fence | 138 / 226 (4 / 0) | 361 / 1,029 (0 / 11) |
| Self-join | 321 / 401 (225 / 0) | 2,022 / 1,986 (930 / 0) |

- **Equivalences** are the only oracle whose two sides reach window code that the other side does not.
- **Self-join** is the most independent reference: Q′ reaches no window code that Q does not, and runs the
  join planner instead (`where.c` on SQLite).
- **Folding** differs in the optimizer (`select.c` on SQLite, the planner on PostgreSQL), the path CODDTest
  targets; the helper query counts as setup.

### First run (4 October, laptop)

Before the campaign, a short campaign (5 seeds × 60 s per oracle) ran on the released engines (SQLite 3.53.4,
PostgreSQL 16.15, DuckDB 1.5.6): 228,169 comparisons, 0 false alarms, and six known behaviours, among them
#24629 and the empty-frame bug in DuckDB 1.5.6 (`results/campaign.md`).

## Answers to the research questions

- **RQ1 Soundness.** Twelve rules state when Q and Q′ must agree. R1, R2, R3 and R7 were validated by
  switching them off, R8 by measuring its error bound (0 of 8,000 groups beyond it); R3 came partly from the
  gate, and R3 and R8 were extended after false alarms in the campaign. The others rest on the prototype and
  on 0 false alarms in the gates and the campaign.
- **RQ2 Reliability.** 0 false alarms in the gates on releases and on development builds, 0 mismatches in 53.5
  million control comparisons, and no false alarm identified in the 1.28 billion campaign comparisons after
  the R3 and R8 fixes. The campaign found two false-alarm sources that the gate had not shown, so a gate of
  3,000 comparisons is necessary but not sufficient.
- **RQ3 Effectiveness.** The oracles found one bug not reported before (DuckDB `RANGE … 0 PRECEDING`, not filed
  because the current release and main no longer show it), one
  regression a week before its public report (PostgreSQL `to_char`), and known behaviours in all three
  engines, in code that NoREC, TLP and PQS do not check. Folding found both of the bugs; the window-changing
  oracles found most known behaviours and re-found the replayed bugs within seconds. The Python prototype
  (`../whole_partition_oracle/`) found a SQLite collation bug not reported before. The number of new bugs is
  small compared with CODDTest and EET.

## Deviations from the proposal, and what is not done

| Item | Proposal | What was done |
|---|---|---|
| Row identity | primary key | `rowid` / `(tableoid, ctid)`; most generated tables have no primary key (`G1_soundness_rules.md`) |
| Implementation | — | queries are built as strings behind a small per-engine adapter, not as SQLancer AST nodes |
| SQLite tables | — | `WITHOUT ROWID` tables, views and virtual tables are skipped |
| Coverage | the code that differs between Q and Q′ | SQLite and PostgreSQL per oracle; window-operator coverage on PostgreSQL 18.0 and DuckDB v2.1.0-alpha against TLP and NoREC in `coverage/duckdb_and_pg_baselines/` |
| EET baseline | compare with EET | run for 1 hour per instance; DuckDB is not supported by EET |
| Baseline reports | — | classified in `results/baseline_classification.md`; the 2 EET reports cannot be checked |
| Reproducibility of findings | — | the table contents behind a finding are not logged, so two DuckDB findings cannot be reproduced |
| DuckDB bug | — | not filed: not seen in 2.0.0 or main of 30 October (`investigations/duckdb_range0_report.md`) |
| G6 presentation | report and presentation | this report; no slides yet |

## How to reproduce

`README.md` describes the setup on a Linux server, a Linux laptop and a Windows laptop, the gates, the
campaign, replay, coverage and the EET baseline. The raw counters (`*.stats.txt`) and the logged mismatches
(`*.findings.log`) behind every table are in `runs/` and `runs24/`; `investigations/` has the reproducers of
the findings.
