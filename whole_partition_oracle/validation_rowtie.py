"""
Hand-written validation set for the row-dependent and tie-sensitive classes: 15 + 15 queries on the same
8-row table as validation.py. Expected answers were worked out by hand (SQLite sorts NULL first in ascending
order; for the tie-sensitive class the key k is appended to ORDER BY as the tiebreaker rule says).

A case passes when (1) the DBMS answer to Q equals the hand answer and (2) the folded query Q' equals Q.

Run:  python3 validation_rowtie.py            (all rules on)
      python3 validation_rowtie.py --ablate   (also with each rule switched off)
"""
import sqlite3
import sys

from oracle import Flags, Query, Win, check, compare
from validation import TABLE   # k, dept (NOCASE), grp, sal, bonus, nm -- see validation.py

FULL_ROWS = "ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING"
DEPT = ["dept"]
CASES = []   # (id, class, Query, expected rows)


def W(fn, arg, part=(), order=None, frame=None, kind="row", text=None, coll=None):
    return Win(fn, arg, list(part), order, frame, text, coll, kind)


def allk(*vals):
    return [(i + 1,) + (v if isinstance(v, tuple) else (v,)) for i, v in enumerate(vals)]


def add(cid, cls, windows, exprs, expected, where=None):
    CASES.append((cid, cls, Query(windows, exprs, where), expected))


# ---------------- row-dependent: one value per row, determined even with ties ----------------
add("RD01", "row", [W("RANK", "", order="sal")], ["{0}"], allk(6, 7, 8, 2, 2, 4, 5, 1))
add("RD02", "row", [W("DENSE_RANK", "", order="sal")], ["{0}"], allk(5, 6, 7, 2, 2, 3, 4, 1))
add("RD03", "row", [W("RANK", "", DEPT, order="sal DESC")], ["{0}"], allk(3, 2, 1, 1, 1, 2, 1, 1))
add("RD04", "row", [W("COUNT", None, order="sal")], ["{0}"], allk(6, 7, 8, 3, 3, 4, 5, 1))
add("RD05", "row", [W("SUM", "sal", order="sal")], ["{0}"], allk(360, 560, 860, 100, 100, 170, 260, None))
add("RD06", "row", [W("SUM", "sal", DEPT, order="sal")], ["{0}"], allk(100, 300, 600, 100, 100, 70, 160, None))
add("RD07", "row", [W("PERCENT_RANK", "", order="sal")], ["{0}"],
    allk(5 / 7, 6 / 7, 1.0, 1 / 7, 1 / 7, 3 / 7, 4 / 7, 0.0))
add("RD08", "row", [W("CUME_DIST", "", order="sal")], ["{0}"],
    allk(0.75, 0.875, 1.0, 0.375, 0.375, 0.5, 0.625, 0.125))
add("RD09", "row", [W("LAG", "sal", order="k")], ["{0}"], allk(None, 100, 200, 300, 50, 50, 70, 90))
add("RD10", "row", [W("LEAD", "nm, 2", order="k")], ["{0}"], allk("carl", "Dan", "dan", None, "Eve", "eve", None, None))
add("RD11", "row", [W("ROW_NUMBER", "", DEPT, order="k")], ["{0}"], allk(1, 2, 3, 1, 2, 1, 2, 1))
add("RD12", "row", [W("AVG", "sal", order="k", frame="ROWS BETWEEN 1 PRECEDING AND CURRENT ROW")], ["{0}"],
    allk(100.0, 150.0, 250.0, 175.0, 50.0, 60.0, 80.0, 90.0))
add("RD13", "row", [W("RANK", "", order="sal")], ["{0}"],              # the helper must keep the WHERE
    [(1, 3), (2, 4), (3, 5), (6, 1), (7, 2)], where="sal >= 70")
add("RD14", "row", [W("COUNT", None, order="grp", frame="RANGE BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING")], ["{0}"],
    allk(6, 6, 1, 6, 6, 8, 6, 8))
add("RD15", "row", [W("MAX", "nm", order="k", frame="ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING",
                      text="nm", coll="BINARY")], ["{0}"],
    allk("bob", "carl", "carl", "dan", "dan", "dan", "eve", "eve"))

# ---------------- tie-sensitive: value depends on the order of tied rows (sal 50 x2, dept, grp) ----------------
T = dict(kind="tie")
add("TS01", "tie", [W("ROW_NUMBER", "", order="sal", **T)], ["{0}"], allk(6, 7, 8, 2, 3, 4, 5, 1))
add("TS02", "tie", [W("ROW_NUMBER", "", DEPT, order="sal", **T)], ["{0}"], allk(1, 2, 3, 1, 2, 1, 2, 1))
add("TS03", "tie", [W("LAG", "k", order="sal", **T)], ["{0}"], allk(7, 1, 2, 8, 4, 5, 6, None))
add("TS04", "tie", [W("LEAD", "bonus", order="sal", **T)], ["{0}"], allk(None, 2.5, None, 0.75, None, 1.0, 1.5, 0.25))
add("TS05", "tie", [W("FIRST_VALUE", "k", ["grp"], order="sal", **T)], ["{0}"], allk(4, 4, 3, 4, 4, 8, 4, 8))
add("TS06", "tie", [W("LAST_VALUE", "k", order="sal", **T)], ["{0}"], allk(1, 2, 3, 4, 5, 6, 7, 8))
add("TS07", "tie", [W("NTILE", "3", order="sal", **T)], ["{0}"], allk(2, 3, 3, 1, 1, 2, 2, 1))
add("TS08", "tie", [W("NTH_VALUE", "nm, 2", DEPT, order="sal", frame=FULL_ROWS, **T)], ["{0}"],
    allk("Alice", "Alice", "Alice", "dan", "dan", "Eve", "Eve", None))
add("TS09", "tie", [W("SUM", "sal", order="sal", frame="ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW", **T)], ["{0}"],
    allk(360, 560, 860, 50, 100, 170, 260, None))
add("TS10", "tie", [W("SUM", "bonus", order="dept", frame="ROWS BETWEEN 1 PRECEDING AND CURRENT ROW", **T)], ["{0}"],
    allk(2.5, 1.5, 2.5, 0.35, 1.0, None, 1.0, 2.6))
add("TS11", "tie", [W("MIN", "nm", order="grp", frame="ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING",
                      text="nm", coll="BINARY", **T)], ["{0}"],
    allk("Alice", "Alice", "carl", "Dan", "Eve", "eve", "Eve", "bob"))
add("TS12", "tie", [W("ROW_NUMBER", "", order="sal", **T)], ["{0}"],    # the helper must keep the WHERE
    [(1, 4), (2, 5), (4, 1), (5, 2), (7, 3)], where="grp = 1")
add("TS13", "tie", [W("LAG", "nm", ["grp"], order="dept", **T)], ["{0}"],
    allk("Eve", "bob", None, "Alice", "Dan", None, None, None))
add("TS14", "tie", [W("FIRST_VALUE", "k", DEPT, order="grp", **T)], ["{0}"], allk(1, 1, 1, 4, 4, 6, 6, 8))
add("TS15", "tie", [W("COUNT", None, order="sal", frame="ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING", **T)], ["{0}"],
    allk(3, 3, 2, 3, 3, 3, 3, 2))


def run(flags, verbose=True):
    con = sqlite3.connect(":memory:")
    for s in TABLE:
        con.execute(s)
    results = []
    for cid, cls, q, expected in CASES:
        qrows = con.execute(q.original_sql(flags.tiebreak)).fetchall()
        ok1, d1, _, _ = compare(expected, qrows, 1e-9)
        res = check(con, q, flags, scale=1.0)
        ok2 = res["status"] == "ok"
        results.append((cid, cls, ok1, ok2, d1 if not ok1 else res.get("detail", res.get("reason", ""))))
    if verbose:
        for cid, cls, ok1, ok2, d in results:
            print(f"{cid}  {cls:4s}  DBMS-answer={'OK ' if ok1 else 'BAD'}  fold={'OK ' if ok2 else 'FAIL'}  {d}")
    return results


def summarize(results):
    return {c: (sum(1 for r in results if r[1] == c and r[2] and r[3]), sum(1 for r in results if r[1] == c))
            for c in ("row", "tie")}


if __name__ == "__main__":
    print("== all rules on ==")
    res = run(Flags())
    print(summarize(res))
    if "--ablate" in sys.argv:
        variants = {
            "helper ignores WHERE (rule 1 off)": Flags(where_in_helper=False),
            "floats rounded to 6 digits (rule 4 off)": Flags(full_precision=False),
            "no tiebreaker on ORDER BY (tiebreaker off)": Flags(tiebreak=False),
        }
        for name, fl in variants.items():
            r = run(fl, verbose=False)
            print(f"\n== {name} ==")
            print("  DBMS answer differs from the hand answer:", [c[0] for c in r if not c[2]] or "none")
            print("  folded query differs from Q:            ", [c[0] for c in r if not c[3]] or "none")
