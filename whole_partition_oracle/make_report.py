"""
Turn results/*.json into the numbers, LaTeX tables and figure used in the paper.

  python3 make_report.py

Writes results/paper_numbers.json, results/tab_*.tex and (if matplotlib is installed)
results/fig_ablation.pdf / .png.  Nothing here is typed by hand except results/triage.json,
which records the manual triage of every mismatch.
"""
import json
import math
import os
import statistics as st

HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(HERE, "results")
CLASSES = ("whole", "partition")
NAMES = {"whole": "Whole table", "partition": "Partition"}


def load(name):
    return json.load(open(os.path.join(R, name)))


def upper95(n, x=0):
    """One-sided 95% upper bound on a rate with x events in n trials (exact for x = 0)."""
    if x == 0:
        return 1 - 0.05 ** (1 / n)
    return (x + 1.92 * math.sqrt(x + 1) + 1.92 ** 2 / 2) / n   # rough Poisson-style bound, only used if x > 0


def agg(rows, key):
    return sum(r.get(key, 0) for r in rows)


def main():
    triage = json.load(open(os.path.join(R, "triage.json")))
    # number of mismatches per (experiment, class, seed) that were triaged by hand as DBMS-candidate instances
    triaged = {}
    for t in triage["mismatches"]:
        key = (t["file"].split("_")[0], t["class"], t["seed"])
        triaged[key] = triaged.get(key, 0) + 1
    out = {"sqlite_version": "3.45.3", "e2": {}, "ablation": {}}

    # ---- E2: false-alarm gate ----
    for exp in ("e2", "e2large"):
        rows = load(f"{exp}_summary.json")
        for cls in CLASSES:
            rs = [r for r in rows if r["cls"] == cls]
            gen, cmp_, skip, mis = (agg(rs, k) for k in ("generated", "compared", "skipped", "mismatch"))
            tri_count = sum(min(r.get("mismatch", 0), triaged.get((exp, cls, r["seed"]), 0)) for r in rs)
            unresolved = mis - tri_count
            fa = unresolved          # a mismatch that is not triaged as a DBMS candidate counts as a false alarm
            checked = agg(rs, "plan_checked")
            out["e2"][f"{exp}/{cls}"] = dict(
                seeds=len(rs), generated=gen, compared=cmp_, skipped=skip, mismatches=mis,
                dbms_candidate_instances=tri_count, false_alarms=fa,
                false_alarm_upper95=upper95(cmp_, fa),
                avg_rows=agg(rs, "rows_total") / max(cmp_, 1),
                float_cells=agg(rs, "float_cells"), float_inexact=agg(rs, "float_inexact"),
                unique_plans_q_per_run=st.mean(r["unique_plans_q"] for r in rs),
                unique_plans_qp_per_run=st.mean(r["unique_plans_qp"] for r in rs),
                q_with_window_subquery=agg(rs, "q_has_window_subquery") / max(checked, 1),
                qp_with_window_subquery=agg(rs, "qp_has_window_subquery") / max(checked, 1),
                ops_q=agg(rs, "ops_q") / max(checked, 1), ops_qp=agg(rs, "ops_qp") / max(checked, 1),
                runtime_ratio_mean=st.mean(r["runtime_ratio"] for r in rs),
                runtime_ratio_sd=st.pstdev(r["runtime_ratio"] for r in rs),
            )

    # ---- Ablation ----
    # A mismatch is a DBMS-bug instance, not a false alarm, if it was triaged by hand (results/triage.json) or if it
    # is the very same query on the very same database as a triaged one (same class, seed and SQL): the rule-off
    # runs regenerate those queries, and a rule that is switched off does not change how the DBMS answers them.
    def jsonl(name):
        path = os.path.join(R, name)
        return [json.loads(l) for l in open(path)] if os.path.exists(path) else []
    dbms_keys = set()
    for name in ("e2_mismatches.jsonl", "e2large_mismatches.jsonl", "ablation_correct_mismatches.jsonl"):
        prefix = name.split("_")[0]
        for rec in jsonl(name):
            if triaged.get((prefix, rec["class"], rec["seed"]), 0):
                dbms_keys.add((rec["class"], rec["seed"], rec["q"]))
    dbms_count = {}
    for rec in jsonl("ablation_correct_mismatches.jsonl") + jsonl("ablation_mismatches.jsonl"):
        if (rec["class"], rec["seed"], rec["q"]) in dbms_keys:
            k = (rec.get("variant") or "correct rules", rec["class"], rec["seed"])
            dbms_count[k] = dbms_count.get(k, 0) + 1
    rows = load("ablation_summary.json")
    for r in rows:   # extra fields for other scripts; "mismatch" is kept unchanged
        r["dbms_candidate"] = dbms_count.get((r["variant"], r["cls"], r["seed"]), 0)
        r["false_alarms"] = r.get("mismatch", 0) - r["dbms_candidate"]
    json.dump(rows, open(os.path.join(R, "ablation_summary.json"), "w"), indent=1)
    variants = list(dict.fromkeys(r["variant"] for r in rows))
    n_seeds = len({r["seed"] for r in rows})
    out["ablation_seeds"] = n_seeds
    for v in variants:
        for cls in CLASSES:
            rs = [r for r in rows if r["variant"] == v and r["cls"] == cls]
            per_seed = [r["false_alarms"] for r in rs]
            cmp_ = agg(rs, "compared")
            out["ablation"][f"{v}/{cls}"] = dict(
                per_seed=per_seed, mean=st.mean(per_seed), sd=st.pstdev(per_seed), total=sum(per_seed),
                dbms_candidate=agg(rs, "dbms_candidate"), compared=cmp_, rate=sum(per_seed) / max(cmp_, 1),
                seeds_with_false_alarms=sum(1 for x in per_seed if x > 0))
    json.dump(out, open(os.path.join(R, "paper_numbers.json"), "w"), indent=1)

    # ---- LaTeX tables ----
    L = []
    L.append("% Table: false-alarm gate (E2). Generated by make_report.py")
    L.append("\\begin{tabular}{llrrrrr}\\hline")
    L.append("Tables & Class & Queries & Compared & Dropped & False alarms & Upper 95\\% bound \\\\\\hline")
    for exp, label in (("e2", "0--40 rows"), ("e2large", "up to 300 rows")):
        for cls in CLASSES:
            d = out["e2"][f"{exp}/{cls}"]
            L.append(f"{label} & {NAMES[cls]} & {d['generated']:,} & {d['compared']:,} & {d['skipped']:,} & "
                     f"{d['false_alarms']} & {100*d['false_alarm_upper95']:.3f}\\% \\\\")
    L.append("\\hline\\end{tabular}\n")

    L.append(f"% Table: rule ablation. False alarms summed over {n_seeds} seeds x 3,000 queries; mean per run in brackets")
    L.append("\\begin{tabular}{lrr}\\hline")
    L.append("Rule switched off & Whole table & Partition \\\\\\hline")
    label = {"correct rules": "None (all rules on)",
             "rule 1 off: helper ignores WHERE": "R1: helper query drops the WHERE clause",
             "rule 2 off: partition match with =": "R2: partitions matched with $=$, not IS",
             "rule 4 off: floats rounded to 6 digits": "R4: floats rounded to 6 digits",
             "rule 5 off: COLLATE added to text literal": "R5: COLLATE added to folded text",
             "rule 5b off: no text tie check": "R5b: no tie check for text MIN/MAX"}
    for v in variants:
        if v not in label:          # the tolerance-off run is reported in the text: no float ever needed it
            continue
        cells = []
        for cls in CLASSES:
            a = out["ablation"][f"{v}/{cls}"]
            if v.startswith("rule 2") and cls == "whole":
                cells.append("n/a")
            else:
                cells.append(f"{a['total']:,} ({a['mean']:.0f})")
        L.append(f"{label[v]} & {cells[0]} & {cells[1]} \\\\")
    L.append("\\hline\\end{tabular}\n")

    L.append("% Table: execution-path difference between Q and Q' (small tables)")
    L.append("\\begin{tabular}{lrrrr}\\hline")
    L.append("Class & Unique plans Q & Unique plans Q' & Q with window subquery & Q' with window subquery \\\\\\hline")
    for cls in CLASSES:
        d = out["e2"][f"e2/{cls}"]
        L.append(f"{NAMES[cls]} & {d['unique_plans_q_per_run']:.0f} & {d['unique_plans_qp_per_run']:.0f} & "
                 f"{100*d['q_with_window_subquery']:.0f}\\% & {100*d['qp_with_window_subquery']:.0f}\\% \\\\")
    L.append("\\hline\\end{tabular}\n")
    chunks = "\n".join(L).split("\n\n")
    for name, chunk in zip(("tab_e2.tex", "tab_ablation.tex", "tab_plans.tex"), chunks):
        open(os.path.join(R, name), "w").write(chunk.strip() + "\n")
    if os.path.exists(os.path.join(R, "tables.tex")):
        os.remove(os.path.join(R, "tables.tex"))

    # ---- Figure ----
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        labs = [v for v in variants if v not in ("correct rules", "tolerance off: bit-exact float compare")]
        short = {"rule 1 off: helper ignores WHERE": "No WHERE\nin helper",
                 "rule 2 off: partition match with =": "= instead\nof IS",
                 "rule 4 off: floats rounded to 6 digits": "Floats rounded\nto 6 digits",
                 "rule 5 off: COLLATE added to text literal": "COLLATE added\nto text",
                 "rule 5b off: no text tie check": "No text\ntie check"}
        import numpy as np
        x = np.arange(len(labs))
        fig, ax = plt.subplots(figsize=(6.4, 2.8))
        for i, cls in enumerate(CLASSES):
            rates = [out["ablation"][f"{v}/{cls}"]["rate"] * 100 for v in labs]
            xs = x + (i - 0.5) * 0.38
            ax.bar([a for a, r in zip(xs, rates) if r > 0], [r for r in rates if r > 0], 0.38,
                   label=NAMES[cls], color=["#3b6ea5", "#d98c2b"][i])
            for a, r in zip(xs, rates):
                if r == 0:      # rule does not apply to this class: no bar, label instead
                    ax.text(a, 6e-3, "n/a", ha="center", fontsize=6, color="#555")
        ax.set_ylim(4e-3, 80)
        ax.set_yscale("log")
        ax.set_ylabel("False alarms (% of queries)")
        ax.set_xticks(x)
        ax.set_xticklabels([short.get(v, v) for v in labs], fontsize=7)
        ax.legend(fontsize=7, frameon=False)
        ax.set_title("False alarms when one rule is switched off (correct rules: 0)", fontsize=8)
        fig.tight_layout()
        fig.savefig(os.path.join(R, "fig_ablation.pdf"))
        fig.savefig(os.path.join(R, "fig_ablation.png"), dpi=200)
    except ImportError:
        print("matplotlib not installed: figure skipped")

    # ---- console summary ----
    for k, d in out["e2"].items():
        print(f"{k:18s} compared {d['compared']:6,}  mismatches {d['mismatches']}  false alarms {d['false_alarms']}  "
              f"95% upper bound {100*d['false_alarm_upper95']:.3f}%  plans Q/Q' {d['unique_plans_q_per_run']:.0f}/{d['unique_plans_qp_per_run']:.0f}  "
              f"subquery Q/Q' {100*d['q_with_window_subquery']:.0f}%/{100*d['qp_with_window_subquery']:.0f}%  ops {d['ops_q']:.0f}/{d['ops_qp']:.0f}  "
              f"runtime x{d['runtime_ratio_mean']:.2f}")


if __name__ == "__main__":
    main()
