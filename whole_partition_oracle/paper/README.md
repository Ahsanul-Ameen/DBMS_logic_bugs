# Paper text for the whole-table and partition classes

`whole_partition_sections.tex` has four blocks. Copy each into the matching section of the team paper
(Phase 5 asks for sections 6 to 9 as listed here):

| Block | Goes into | Content |
|---|---|---|
| A | 6. Methodology / Proposed Approach | setting, whole-table rule, partition rule, safety rules R1, R2, R4, R5, R5b, example |
| B | 7. Implementation / Experimental Setup | prototype, databases, queries, comparison, metrics, runs |
| C | 8. Results / Analysis | validation, false-alarm gate, ablation, plans, cost, the candidate SQLite bug |
| D | 9. Discussion | strengths, weaknesses, limits of the evidence |

## Files to copy with it
* `results/tab_e2.tex`, `results/tab_ablation.tex`, `results/tab_plans.tex` (the text uses `\input{results/...}`)
* `fig_ablation.pdf` (in this folder; also `results/fig_ablation.png`)
* The text uses plain `tabular` with `\hline` and `verbatim`, no extra packages. It has **not been compiled** (no LaTeX on the machine it was written on): compile it in Overleaf first.
* `\ref{sec:baselines}` is not defined here; point it at the baseline-comparison section or remove the sentence.

## Numbers
All numbers in the text come from `results/paper_numbers.json`. After any new run: `./run_all.sh`, then compare the text with that file.
The text still needs: PostgreSQL results (Raya), baseline comparison (Ahsanul), the other two classes (Dung), and the outcome of the SQLite bug check.
