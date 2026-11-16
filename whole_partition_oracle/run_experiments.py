"""
Experiments for the whole-table and partition classes (SQLite).

  python3 run_experiments.py e2        # correct rules, small tables (0-40 rows), 3,000 queries/class/seed
  python3 run_experiments.py e2large   # correct rules, half of the tables have 100-300 rows
  python3 run_experiments.py ablation  # each rule switched off (seeds 1-10)
  python3 run_experiments.py all       # all three
Options: --queries N (default 3000)  --seeds 1 2 3 4 5 (default)

Results go to results/*.json. Every mismatch (candidate false alarm / DBMS bug) is written to
results/*_mismatches.jsonl with the full database script so it can be replayed and triaged by hand.
"""
import argparse
import json
import os
import random
import sqlite3
import time
from collections import Counter

from oracle import Flags, check, gen_db, gen_query, open_db

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "results")
QUERIES_PER_DB = 10
CLASSES = ("whole", "partition")


def has_window_subquery(plan):
    return any("CO-ROUTINE" in p or "SUBQUERY" in p for p in plan)


def run_one(cls, seed, n_queries, flags, mismatch_file=None, large=False, variant=None):
    rng = random.Random(f"{cls}-{seed}" + ("-large" if large else ""))
    stats, kinds, skips = Counter(), Counter(), Counter()
    t_q = t_or = 0.0
    plans_q, plans_qp = set(), set()
    done = 0
    while done < n_queries:
        db = gen_db(rng, large=large)
        con = open_db(db)
        for _ in range(min(QUERIES_PER_DB, n_queries - done)):
            q = gen_query(rng, db, cls)
            r = check(con, q, flags, db.scale)
            done += 1
            stats["generated"] += 1
            if r["status"] == "skip":
                stats["skipped"] += 1
                skips[r["reason"].split(":")[0]] += 1
                continue
            stats["compared"] += 1
            stats["float_cells"] += r.get("float_cells", 0)
            stats["float_inexact"] += r.get("float_inexact", 0)
            stats["rows_total"] += r.get("rows", 0)
            t_q += r.get("t_q", 0.0)
            t_or += r.get("t_oracle", 0.0)
            if "plan_q" in r and "plan_qp" in r:
                plans_q.add(r["plan_q"])
                plans_qp.add(r["plan_qp"])
                stats["ops_q"] += r["ops_q"]
                stats["ops_qp"] += r["ops_qp"]
                stats["plan_checked"] += 1
                stats["q_has_window_subquery"] += has_window_subquery(r["plan_q"])
                stats["qp_has_window_subquery"] += has_window_subquery(r["plan_qp"])
            if r["status"] == "ok":
                stats["ok"] += 1
            else:
                stats["mismatch"] += 1
                kinds[r["kind"]] += 1
                if mismatch_file:
                    mismatch_file.write(json.dumps({
                        "class": cls, "seed": seed, "large": large, "variant": variant, "sqlite": sqlite3.sqlite_version,
                        "db_script": db.script, "q": r["q"], "qp": r.get("qp"), "detail": r["detail"],
                        "windows": [vars(w) for w in q.windows], "exprs": q.exprs, "where": q.where}) + "\n")
        con.close()
    out = dict(stats)
    out.update(cls=cls, seed=seed, large=large, mismatch_kinds=dict(kinds), skip_reasons=dict(skips),
               unique_plans_q=len(plans_q), unique_plans_qp=len(plans_qp),
               runtime_ratio=(t_or / t_q) if t_q else None)
    return out


def e2(args, large=False):
    name = "e2large" if large else "e2"
    os.makedirs(OUT, exist_ok=True)
    rows = []
    with open(os.path.join(OUT, f"{name}_mismatches.jsonl"), "w") as mf:
        for cls in CLASSES:
            for seed in args.seeds:
                t0 = time.time()
                r = run_one(cls, seed, args.queries, Flags(), mf, large)
                r["wall_s"] = round(time.time() - t0, 1)
                rows.append(r)
                print(f"{name} {cls:9s} seed {seed}: generated {r['generated']}, compared {r.get('compared',0)}, "
                      f"skipped {r.get('skipped',0)}, mismatches {r.get('mismatch',0)}  ({r['wall_s']}s)", flush=True)
    json.dump(rows, open(os.path.join(OUT, f"{name}_summary.json"), "w"), indent=1)


def ablation(args):
    os.makedirs(OUT, exist_ok=True)
    variants = {
        "correct rules": Flags(),
        "rule 1 off: helper ignores WHERE": Flags(where_in_helper=False),
        "rule 2 off: partition match with =": Flags(null_safe=False),
        "rule 4 off: floats rounded to 6 digits": Flags(full_precision=False),
        "rule 5 off: COLLATE added to text literal": Flags(collate_text=True),
        "rule 5b off: no text tie check": Flags(text_tie_check=False),
        "tolerance off: bit-exact float compare": Flags(float_tolerance=False),
    }
    rows = []
    # Mismatches with all rules on are kept apart: they are DBMS-bug candidates to triage, not false alarms
    # of a naive rule (see triage.py and results/triage.json).
    with open(os.path.join(OUT, "ablation_mismatches.jsonl"), "w") as mf, \
         open(os.path.join(OUT, "ablation_correct_mismatches.jsonl"), "w") as cf:
        for name, fl in variants.items():
            for cls in CLASSES:
                for seed in args.seeds:
                    r = run_one(cls, seed, args.queries, fl, cf if name == "correct rules" else mf, variant=name)
                    r["variant"] = name
                    rows.append(r)
                tot = sum(x.get("mismatch", 0) for x in rows if x["variant"] == name and x["cls"] == cls)
                print(f"{name:44s} {cls:9s} mismatches over {len(args.seeds)} seeds (before triage): {tot}", flush=True)
    json.dump(rows, open(os.path.join(OUT, "ablation_summary.json"), "w"), indent=1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("exp", choices=["e2", "e2large", "ablation", "all"])
    ap.add_argument("--queries", type=int, default=3000)
    ap.add_argument("--seeds", type=int, nargs="+", default=None,
                    help="default: 1-5 for e2/e2large, 1-10 for the ablation (10 seeds are needed for the "
                         "Mann-Whitney U test with Holm correction to reach p < 0.05)")
    a = ap.parse_args()
    explicit_seeds = a.seeds
    if a.exp in ("e2", "all"):
        a.seeds = explicit_seeds or [1, 2, 3, 4, 5]
        e2(a)
    if a.exp in ("e2large", "all"):
        a.seeds = explicit_seeds or [1, 2, 3, 4, 5]
        e2(a, large=True)
    if a.exp in ("ablation", "all"):
        a.seeds = explicit_seeds or list(range(1, 11))
        ablation(a)
