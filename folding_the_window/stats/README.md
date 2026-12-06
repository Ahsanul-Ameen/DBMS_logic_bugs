# Statistics over seeds

`mwu.py`: Mann-Whitney U (two-sided, exact for small samples, ties handled), Vargha-Delaney A12 and
Holm correction, in pure Python. Checked against scipy on 384 random cases (exact test without ties,
exact permutation test with ties): identical p-values.

```
python3 mwu.py ablation  ../../whole_partition_oracle/results/ablation_summary.json
python3 mwu.py firsthour ../runs24
```

`runs24/` is the 24-hour campaign (PR #3), in `folding_the_window/runs24/`.

## Analyses

| File | Question | Data |
|---|---|---|
| `results/statistics_ablation.md/.tex` | Does switching a safety rule off cause more false alarms? | `whole_partition_oracle/results/ablation_summary.json` (PR #6), 10 seeds, `false_alarms` field |
| `results/statistics_first_hour.md/.tex` | Same time budget: do the window oracles report more than SQLancer's oracles? | `runs24/` (c24 first hour vs b24) |

## What the results support

1. **Why 10 seeds.** For 5 against 5, the smallest two-sided p-value possible at all is 2/252 = 0.0079,
   so Holm over 9 comparisons can reach at best 0.071. The "Holm p <= 0.024" quoted in PR #3 is what
   3 comparisons give (3 x 0.0079).
2. **With 10 seeds (PR #6), 8 of the 9 comparisons are significant.** R1, R2, R4 and R5 on both classes:
   A12 = 1.00, Holm p = 9.7e-5. R5b on partitions: A12 = 0.95, Holm p = 2.4e-4. R5b on whole-table
   queries is rare (8 false alarms over 10 seeds, 6 seeds at 0): A12 = 0.70, exact p = 0.087, not
   significant. The normal approximation gives 0.035 here, which is wrong because 16 of the 20 values
   are tied at 0; the exact permutation p (scipy `permutation_test`, all 184,756 splits) is 0.0867.
3. **The first-hour comparison shows no significant difference after Holm (35 comparisons).** Most cells
   are 0 on both sides. Where the window side is higher, it is FENCE (and SELFJOIN on DuckDB), and on
   FENCE that is mostly the "designed table" category, which fires at 0.00 h in every seed. On the
   baseline side none of the reports is a confirmed bug (`../results/baseline_classification.md`), so the
   comparison counts reports, not bugs.

## Limits
* Seeds are the unit of replication. With 5 seeds per group (runs24) the tests have little power; the ablation uses 10.
* "Report" is not "bug" on either side; the 9 baseline reports are classified in `../results/baseline_classification.md` (none is a confirmed bug).
* There is no per-seed coverage, so coverage cannot be tested over seeds; it stays descriptive.
