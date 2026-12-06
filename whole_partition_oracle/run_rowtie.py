"""
Experiments for the row-dependent and tie-sensitive classes (SQLite), same design as run_experiments.py:

  python3 run_rowtie.py e2        # all rules on, tables 0-40 rows, seeds 1-5, 3,000 queries per class and seed
  python3 run_rowtie.py e2large   # all rules on, half of the tables 100-300 rows, seeds 1-5
  python3 run_rowtie.py ablation  # each rule switched off, seeds 1-10
  python3 run_rowtie.py all

Writes results/rowtie_*_summary.json and results/rowtie_*_mismatches.jsonl (the rule-off mismatch file is
git-ignored; it is recreated by this script). The whole-table and partition results are not touched.
"""
import argparse
import json
import os
import time

from oracle import Flags
from run_experiments import OUT, run_one

CLASSES = ("row", "tie")


def e2(args, large=False):
    name = "rowtie_e2large" if large else "rowtie_e2"
    rows = []
    with open(os.path.join(OUT, f"{name}_mismatches.jsonl"), "w") as mf:
        for cls in CLASSES:
            for seed in args.seeds or [1, 2, 3, 4, 5]:
                t0 = time.time()
                r = run_one(cls, seed, args.queries, Flags(), mf, large)
                r["wall_s"] = round(time.time() - t0, 1)
                rows.append(r)
                print(f"{name} {cls:4s} seed {seed}: compared {r.get('compared', 0)}, skipped {r.get('skipped', 0)}, "
                      f"mismatches {r.get('mismatch', 0)} ({r['wall_s']}s)", flush=True)
    json.dump(rows, open(os.path.join(OUT, f"{name}_summary.json"), "w"), indent=1)


def ablation(args):
    variants = {
        "correct rules": Flags(),
        "rule 1 off: helper ignores WHERE": Flags(where_in_helper=False),
        "rule 4 off: floats rounded to 6 digits": Flags(full_precision=False),
        "rule 5 off: COLLATE added to text literal": Flags(collate_text=True),
        "rule 5b off: no text tie check": Flags(text_tie_check=False),
        "tiebreaker off: no key in ORDER BY": Flags(tiebreak=False),
    }
    rows = []
    with open(os.path.join(OUT, "rowtie_ablation_mismatches.jsonl"), "w") as mf, \
         open(os.path.join(OUT, "rowtie_ablation_correct_mismatches.jsonl"), "w") as cf:
        for name, fl in variants.items():
            for cls in CLASSES:
                for seed in args.seeds or list(range(1, 11)):
                    r = run_one(cls, seed, args.queries, fl, cf if name == "correct rules" else mf, variant=name)
                    r["variant"] = name
                    rows.append(r)
                tot = sum(x.get("mismatch", 0) for x in rows if x["variant"] == name and x["cls"] == cls)
                print(f"{name:44s} {cls:4s} mismatches (before triage): {tot}", flush=True)
    json.dump(rows, open(os.path.join(OUT, "rowtie_ablation_summary.json"), "w"), indent=1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("exp", choices=["e2", "e2large", "ablation", "all"])
    ap.add_argument("--queries", type=int, default=3000)
    ap.add_argument("--seeds", type=int, nargs="+", default=None)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    if a.exp in ("e2", "all"):
        e2(a)
    if a.exp in ("e2large", "all"):
        e2(a, large=True)
    if a.exp in ("ablation", "all"):
        ablation(a)
