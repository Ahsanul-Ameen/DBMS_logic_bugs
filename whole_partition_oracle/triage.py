"""
Triage helper: replay every mismatch in results/e2*_mismatches.jsonl and test the
"multi-window interaction" hypothesis.

For a mismatch with two windows, each select-list expression is also run ALONE (one window per
query). If the alone-version agrees with the folded query Q' on the cell that differs, but the
two-window original Q disagrees, the original query changes its answer only because of the second
window. A single-window query that already disagrees would be something else.

Output: one line per mismatch with the verdict. Verdicts are evidence for the manual check, not a
replacement for it.
"""
import glob
import json
import os
import sqlite3
import sys

from oracle import Query, Win, compare

HERE = os.path.dirname(os.path.abspath(__file__))


def load(rec):
    wins = [Win(**w) for w in rec["windows"]]
    return Query(wins, rec["exprs"], rec["where"])


def rows(con, sql):
    return {r[0]: r for r in con.execute(sql).fetchall()}


def main():
    n = 0
    for path in sorted(glob.glob(os.path.join(HERE, "results", "e2*_mismatches.jsonl")) + glob.glob(os.path.join(HERE, "results", "ablation_correct_mismatches.jsonl"))):
        for line in open(path):
            rec = json.loads(line)
            n += 1
            con = sqlite3.connect(":memory:")
            for s in rec["db_script"]:
                con.execute(s)
            q = load(rec)
            qrows, prows = rows(con, rec["q"]), rows(con, rec["qp"])
            bad_cols = sorted({i for k in qrows for i in range(1, len(qrows[k]))
                               if k in prows and qrows[k][i] != prows[k][i]})
            verdicts = []
            for col in bad_cols:
                # expression number col-1 uses the window(s) {i}; find which windows it references
                expr = q.exprs[col - 1]
                used = [i for i in range(len(q.windows)) if "{%d}" % i in expr]
                # re-index to a one-expression query containing only those windows
                remap = {old: new for new, old in enumerate(used)}
                e = expr
                for old in used:
                    e = e.replace("{%d}" % old, "{%d}" % (100 + remap[old]))
                for new in range(len(used)):
                    e = e.replace("{%d}" % (100 + new), "{%d}" % new)
                alone = Query([q.windows[i] for i in used], [e], q.where)
                arows = rows(con, alone.original_sql())
                differs_from_qp = [k for k in qrows if arows[k][1] != prows[k][col]]
                same_as_q = [k for k in qrows if arows[k][1] == qrows[k][col]]
                verdicts.append((col, expr, len(used), len(differs_from_qp), len(same_as_q), len(qrows)))
            print(f"[{n}] {os.path.basename(path)} class={rec['class']} seed={rec['seed']} rows={len(qrows)}")
            print("    Q :", rec["q"][:200])
            for col, expr, nw, d_qp, s_q, tot in verdicts:
                if len(q.windows) == 1:
                    kind = "single-window query already differs -> not the two-window pattern"
                elif d_qp == 0:
                    kind = "expression run ALONE agrees with Q' -> original answer changes only because of the 2nd window"
                else:
                    kind = "expression alone still disagrees with Q' -> something else"
                print(f"    column {col}: {expr!r} uses {nw} window(s); alone-vs-Q' differing rows={d_qp}; {kind}")
    if n == 0:
        print("no mismatches")


if __name__ == "__main__":
    main()
