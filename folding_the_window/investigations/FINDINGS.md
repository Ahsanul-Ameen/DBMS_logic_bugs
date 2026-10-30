# Two findings from the 24-hour campaign, investigated on the laptop (6 October 2026)

Both first appeared in the seed-1 folding runs on the server (`csa-grads`). Both were reproduced here
without the server: PostgreSQL 16.15 and DuckDB 1.5.6 (Python package), plus the DuckDB command-line
releases in `..\replay\engines\duckdb\`.

## 1. PostgreSQL folding mismatches on `float4`: a false alarm of our oracle

**Campaign observation.** 5 mismatches in 645,520 comparisons on PostgreSQL `master`, all from one
database: `SUM(t1.c2) OVER (PARTITION BY t1.c1)` gave 2.136625, the `GROUP BY` helper gave 2.1366253.

**Reproduction** (`float4_sum_order.py`, 2,000 random tables, PostgreSQL 16.15):

| Column type | Partitions | Window SUM ≠ GROUP BY SUM | Largest relative difference |
|---|---|---|---|
| `float4` | 5,918 | 670 | 1.8e-5 (−3269179.8 vs −3269120.0) |
| `float8` | 5,913 | 1,597 | 1.4e-13 |

**Cause.** The two plans add the same numbers in a different order, and floating-point addition rounds.
Both results are correct. The oracle compares with a relative tolerance of 1e-9, which `float8` passes in
this data and `float4` does not.

**A fixed relative tolerance is not sound for either type.** When large values cancel (the example above
mixes numbers near 1e9 with fractions), the relative difference of the sum can be arbitrarily large.
`float8` passed here only because its rounding unit is small.

**Fix for rule R8.** For a floating-point `SUM` or `AVG`, bound the difference by the rounding error of the
summation, not by the size of the result:

    |window − helper| ≤ 2 · n · u · Σ|x|

with n the number of summed rows, u = 2⁻²⁴ for single precision and 2⁻⁵³ for double, and Σ|x| the sum of
absolute values. The helper query can return `COUNT(x)` and `SUM(ABS(x))` next to the aggregate. A simpler
alternative is to test floating-point sums for NULL-ness only when the helper is a different plan.

## 2. DuckDB: `EXCLUDE TIES` sometimes drops the current row. A real, intermittent wrong result

**Campaign observation.** On DuckDB `main` (2.1.0-dev), the folding oracle's helper and Q ran the same
window, `MAX(c1 COLLATE "binary") OVER (ORDER BY c0 DESC RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING
EXCLUDE TIES)`, and returned different values.

**Minimal script** (`duckdb_exclude_ties_minimal.sql`):

```sql
CREATE TABLE t(c0 INTEGER, c1 VARCHAR);
INSERT INTO t VALUES (1, 'x'), (-3, 'x'), (-3, 'x');
SELECT rowid, c0, c1,
       COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES) AS n
FROM t ORDER BY rowid;
```

**Expected** `n` = 3, 1, 1. For each of the two tied rows (c0 = −3) the frame is the row itself: the other
tied row is excluded, the current row is not.

**Observed.** The same script returns 3, 1, 1 in most runs and 3, 1, **0** in the others: the frame of one
tied row is empty.

| DuckDB | Runs | Wrong |
|---|---|---|
| 1.1.3 (command line) | 150 | 0 |
| 1.2.0 (command line) | 150 | 0 |
| 1.5.5 (command line) | 150 | 6 |
| 1.5.6 (Python, fresh connection each time) | 60 | 13 |
| 1.5.6 (Python, one connection, query repeated) | 60 | 7 |
| `main` 2.1.0-dev (campaign on the server) | — | seen once in 1.2 million folding comparisons |

- **It is not our oracle.** The expected value was computed independently from the definition of the frame
  (`duckdb_exclude_ties.py`: 3,000 random tables, the direct query was wrong in 30, the same query inside a
  subquery in 10, and the two disagreed in 32).
- **It is a regression** between 1.2.0 and 1.5.5, as far as 150 clean runs on the older releases show.
- **Other functions are affected too:** `COUNT(*)`, `SUM`, `FIRST_VALUE` and `string_agg` over the same
  frame each returned the empty-frame answer (0 or NULL) for a tied row in at least one of 60 runs.
- **What is not established.** Because the failure is intermittent and its rate varies from batch to batch
  (0 to 13 in 60), the runs with other frames, `SET threads = 1` and `PRAGMA disable_optimizer` that showed
  no failure prove nothing. Which frames and settings are affected is open.
- **Whether it is already reported is not settled.** One search found DuckDB issue #13598 ("Window range
  ending in `0 preceding` invalid result"), which is an older, deterministic problem with `0 PRECEDING`
  alone. I found no report of this intermittent one. It has not been reported by us.

**Why folding found it.** The helper and Q are the same window query run twice. Folding assumes a window
has one value per row; an engine that answers the same query differently from run to run breaks that
assumption. This is the first finding of the folding oracle itself, and the control (same queries, nothing
compared) cannot see it.

## Update of 25 October 2026 (csa-grads, after the campaign)

### DuckDB `RANGE … 0 PRECEDING`: not specific to `EXCLUDE TIES`, and the same bug as a fixed issue

- **Without `EXCLUDE`.** The campaign logged 4 more nondeterministic answers (folding seeds 2 and 5, fence
  seed 5), none with `EXCLUDE`; all have a `RANGE` frame ending in `0 PRECEDING`. On the campaign's build
  (main fc2df0ff53 of 4 October), with a fresh connection per run:

  ```sql
  CREATE TABLE t(c0 INTEGER, c1 VARCHAR);
  INSERT INTO t VALUES (1, 'x'), (-3, 'x'), (-3, 'x');
  SELECT rowid, COUNT(c1) OVER (ORDER BY c0 RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING) FROM t ORDER BY rowid;
  ```

  | Query | Default threads | `SET threads = 1` |
  |---|---|---|
  | without `EXCLUDE` (expected 3, 2, 2) | 5 wrong in 1,000 (3, 1, 1) | 1 wrong in 1,000 |
  | with `EXCLUDE TIES` (expected 3, 1, 1) | 2 wrong in 1,000 (3, 1, 0) | — |

  The wrong answer is the frame ending at the current row instead of at its last peer. One thread does not
  avoid it, so it is not only a race between worker threads.
- **DuckDB 1.4.5** (Python package): wrong in **1,000 of 1,000** runs for both queries. That is issue
  [#23664](https://github.com/duckdb/duckdb/issues/23664) ("RANGE offset 0 frames can split duplicate ORDER BY
  peers", 7 July 2026), fixed by PR #23710 on 9 July 2026 ("Use the peer bounds instead of the row number for
  RANGE 0 PRECEDING/FOLLOWING"). The build of 4 October contains that fix and still gives the wrong answer in
  about 0.5% of runs, so the fix is incomplete. The earlier reading of "a regression between 1.2.0 and
  1.5.5" (section 2) is superseded: 1.4.5 always fails, 1.5.x and main fail sometimes.
- **Still on today's main.** CLI built from main 1641475ef1 (23 October), 1,000 runs each: 25 wrong with the
  default 48 threads, 0 with `SET threads = 1`, and 41 wrong with `EXCLUDE TIES`. Draft issue:
  `duckdb_range0_report.md`.
- **Not reported yet.** A search of DuckDB's issues on 25 October found no report of the intermittent case.

### PostgreSQL `to_char` zero byte: reported by someone else and fixed

- **PostgreSQL 18.6** (built from REL_18_STABLE on 25 October): `to_char(1, '9.')` is `20 31` (2 bytes): the
  point is dropped, there is no zero byte. On master (03985e1e of 5 October) it is `20 31 00`.
- **Reported** as PostgreSQL bug #19771 on 18 October 2026 by another person ("to_char(): NUL byte in result
  for formats with a trailing decimal point (regression from ec352b37d)"); **fixed** on master by commit
  776df8a6d7 on 20 October 2026 (Tom Lane, back-patched to 19 only). The commit says the old branches drop the
  output after the point (the 18.6 result above) and are left unchanged on purpose.
- So this campaign found it independently, on 9 to 12 October, a week before the public report; it is not a
  new report any more.

### DuckDB internal error and `DENSE_RANK`: not reproduced

- **Internal error** "Attempted to access index 0 within vector of size 0" in a folded query (folding seed 3):
  the oracle does not log the table contents, and 460 tables rebuilt from the logged rows (several column
  types, constraints, deletes, updates) did not reproduce it. The message is that of the race of issues #22846
  and #25713 (a filtered window over all rows, after a `WHERE` that leaves few rows); that issue's reproducer
  gives 0 errors in 10,000 runs on the campaign's build, so it is fixed there, and this is another path or a
  rarer one. Not reportable without a reproducer.
- **`DENSE_RANK`** (self-join, seeds 4 and 5, 7 counted): the self-join reference is higher by 1 below some
  value. Tests with −0.0, 0.0, NaN, −NaN, ±infinity and NULL in `REAL` and `DOUBLE` agree, so the cause is
  open; the table contents are not logged.
- **For the future:** logging the tables of a database with a finding (the `CREATE`/`INSERT` statements) would
  make such findings reproducible.

## Update of 30 October 2026: DuckDB `RANGE … 0 PRECEDING` not filed

Retested before filing, three-row reproducer, wrong answers per run, default threads:

| DuckDB | Platform | Plain | `EXCLUDE TIES` |
|---|---|---|---|
| main 8a36360cc6 (30 October) | csa-grads | 0 / 1,000 (also with `SET threads = 1`) | 0 / 1,000 |
| main 1641475ef1 (23 October), rerun | csa-grads | 30 / 1,000 | 26 / 1,000 |
| 2.0.0, official binary and built from source | csa-grads | 0 / 1,000 each | 0 / 1,000 each |
| 1.5.6, official binary and built from source | csa-grads | 0 / 1,000 each | 0 / 1,000 each |
| 1.5.5, official binary | csa-grads | 0 / 1,000 | 0 / 1,000 |
| 2.0.0, official binary | Windows laptop | 0 / 1,000 | 0 / 1,000 |
| 1.5.5, official binary | Windows laptop | not run | 75 / 1,000 |

- **Not filed.** The current release (2.0.0) is clean on both platforms, on the same laptop where 1.5.5 still
  fails, and main of 30 October is clean on Linux. DuckDB would have nothing to reproduce.
- **Not established.** Which commit removed it; whether main of 30 October is clean on Windows; the cause.
  2.0.0 is an ancestor of the failing main of 23 October, so the failure on main comes from commits that are not
  in 2.0.0, while 1.5.5 shows it only on Windows. The 25 October wording "the fix is incomplete" describes
  what was seen, not a known cause.
- **Corrects** the 25 October note "1.5.x and main fail sometimes": 1.5.5 and 1.5.6 failed on Windows, not on
  Linux.
