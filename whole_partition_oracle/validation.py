"""
Hand-written validation set (experiment E1): 15 whole-table + 15 partition queries,
plus 1 safety-condition case. Expected answers were worked out by hand from the table
below, NOT copied from the DBMS output.

A case passes when
  (1) the DBMS answer to Q equals the hand answer, and
  (2) the oracle folds Q to Q' and Q' returns the same rows as Q.

Run:  python3 validation.py            (correct rules)
      python3 validation.py --ablate   (also run with each rule switched off)
"""
import sqlite3
import sys
from dataclasses import replace

from oracle import Flags, Query, Win, check, compare

TABLE = [
    "CREATE TABLE t(k INTEGER PRIMARY KEY, dept TEXT COLLATE NOCASE, grp INTEGER, "
    "sal INTEGER, bonus REAL, nm TEXT)",
    "INSERT INTO t VALUES (1,'eng',1,100,1.5,'bob')",
    "INSERT INTO t VALUES (2,'eng',1,200,NULL,'Alice')",
    "INSERT INTO t VALUES (3,'ENG',2,300,2.5,'carl')",   # NOCASE: same partition as 'eng'
    "INSERT INTO t VALUES (4,'ops',1,50,0.25,'Dan')",
    "INSERT INTO t VALUES (5,'ops',1,50,0.75,'dan')",
    "INSERT INTO t VALUES (6,NULL,NULL,70,NULL,NULL)",   # NULL partition
    "INSERT INTO t VALUES (7,NULL,1,90,1.0,'Eve')",
    "INSERT INTO t VALUES (8,'hr',NULL,NULL,0.1,'eve')",  # NULL sal in its own partition
]

FULL_ROWS = "ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING"
FULL_RANGE = "RANGE BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING"


def W(fn, arg=None, part=(), order=None, frame=None, text=None, coll=None):
    return Win(fn, arg, list(part), order, frame, text, coll)


def allk(*vals_per_row):
    return [(i + 1,) + (v if isinstance(v, tuple) else (v,)) for i, v in enumerate(vals_per_row)]


def same(v, n=8):
    return allk(*([v] * n))


DEPT = ["dept"]
CASES = []   # (id, class, Query, expected rows)


def add(cid, cls, windows, exprs, expected, where=None):
    CASES.append((cid, cls, Query(windows, exprs, where), expected))


# ---------------- whole table ----------------
add("WT01", "whole", [W("COUNT", None, order=None)], ["{0}"], same(8))
add("WT02", "whole", [W("COUNT", "sal")], ["{0}"], same(7))
add("WT03", "whole", [W("SUM", "sal")], ["{0}"], same(860))
add("WT04", "whole", [W("AVG", "sal")], ["{0}"], same(860 / 7))
add("WT05", "whole", [W("MIN", "sal"), W("MAX", "sal")], ["{0}", "{1}"], same((50, 300)))
add("WT06", "whole", [W("COUNT", None)], ["{0}"],            # WHERE must be kept in the helper
    [(1, 5), (2, 5), (3, 5), (6, 5), (7, 5)], where="sal > 60")
add("WT07", "whole", [W("MIN", "sal")], ["sal - {0}"],
    allk(50, 150, 250, 0, 0, 20, 40, None))
add("WT08", "whole", [W("MAX", "sal")], ["CASE WHEN sal > {0} / 2 THEN 1 ELSE 0 END"],
    allk(0, 1, 1, 0, 0, 0, 0, 0))
add("WT09", "whole", [W("SUM", "bonus")], ["{0}"], same(6.1))
add("WT10", "whole", [W("COUNT", None, order="sal", frame=FULL_ROWS)], ["{0}"], same(8))
add("WT11", "whole", [W("MAX", "sal", order="k", frame=FULL_RANGE)], ["{0}"], same(300))
add("WT12", "whole", [W("COUNT", None), W("SUM", "sal")], ["{0}", "{1}"],
    [(8, 1, None)], where="sal IS NULL")
add("WT13", "whole", [W("COUNT", None)], ["{0}"], [], where="sal > 1000")
add("WT14", "whole", [W("SUM", "sal"), W("TOTAL", "sal")], ["typeof({0})", "typeof({1})"],
    same(("integer", "real")))
add("WT15", "whole", [W("MAX", "nm", text="nm", coll="BINARY"), W("MIN", "nm", text="nm", coll="BINARY")],
    ["{0}", "{1}"], same(("eve", "Alice")))

# ---------------- partition ----------------
add("PT01", "partition", [W("COUNT", None, DEPT)], ["{0}"], allk(3, 3, 3, 2, 2, 2, 2, 1))
add("PT02", "partition", [W("SUM", "sal", DEPT)], ["{0}"], allk(600, 600, 600, 100, 100, 160, 160, None))
add("PT03", "partition", [W("AVG", "sal", DEPT)], ["{0}"], allk(200.0, 200.0, 200.0, 50.0, 50.0, 80.0, 80.0, None))
add("PT04", "partition", [W("MIN", "sal", DEPT), W("MAX", "sal", DEPT)], ["{0}", "{1}"],
    allk((100, 300), (100, 300), (100, 300), (50, 50), (50, 50), (70, 90), (70, 90), (None, None)))
add("PT05", "partition", [W("COUNT", None, DEPT)], ["{0}"], [(6, 2), (7, 2)], where="dept IS NULL")  # NULL partition
add("PT06", "partition", [W("COUNT", None, DEPT)], ["{0}"], [(1, 3), (2, 3), (3, 3)], where="dept = 'eng'")  # NOCASE
add("PT07", "partition", [W("COUNT", None, DEPT)], ["{0}"],        # WHERE must be kept in the helper
    [(1, 1), (4, 2), (5, 2), (6, 2), (7, 2)], where="sal <= 100 AND sal IS NOT NULL")
add("PT08", "partition", [W("AVG", "sal", DEPT)], ["sal - {0}"],
    allk(-100.0, 0.0, 100.0, 0.0, 0.0, -10.0, 10.0, None))
add("PT09", "partition", [W("AVG", "sal", DEPT)], ["CASE WHEN sal >= {0} THEN 'hi' ELSE 'lo' END"],
    allk("lo", "hi", "hi", "hi", "hi", "lo", "hi", "lo"))
add("PT10", "partition", [W("SUM", "bonus", DEPT)], ["{0}"], allk(4.0, 4.0, 4.0, 1.0, 1.0, 1.0, 1.0, 0.1))
add("PT11", "partition", [W("COUNT", "bonus", DEPT)], ["{0}"], allk(2, 2, 2, 2, 2, 1, 1, 1))
add("PT12", "partition", [W("COUNT", None, ["dept", "grp"]), W("SUM", "sal", ["dept", "grp"])], ["{0}", "{1}"],
    allk((2, 300), (2, 300), (1, 300), (2, 100), (2, 100), (1, 70), (1, 90), (1, None)))
add("PT13", "partition", [W("COUNT", None, ["grp"])], ["{0}"], allk(5, 5, 1, 5, 5, 2, 5, 2))
add("PT14", "partition", [W("MAX", "sal", DEPT, order="k", frame=FULL_ROWS)], ["{0}"],
    allk(300, 300, 300, 50, 50, 90, 90, None))
add("PT15", "partition", [W("SUM", "sal", DEPT)], ["typeof({0})"],
    allk(*(["integer"] * 7 + ["null"])))

# collation case (rule 5). In SQLite a window MAX() result is not a column, so it has no collation and
# 'ops' = 'OPS' compares BINARY -> 0. The folded literal must therefore NOT be given COLLATE NOCASE.
# (PostgreSQL derives collation through the aggregate, so this rule is DBMS-specific; see README.)
add("CL01", "collation", [W("MAX", "dept", text="dept", coll="NOCASE")], ["{0} = 'OPS'"],
    [(4, 0), (5, 0)], where="dept = 'ops'")

# safety-condition case: MAX over a NOCASE column where the extreme value has byte-different ties
# ('eng' and 'ENG' compare equal, so which one MAX returns is not defined) -> oracle must decline.
SAFETY = ("SC01", Query([W("MAX", "dept", text="dept", coll="NOCASE")], ["{0}"], "dept IN ('eng','ENG')"))


def run(flags, verbose=True):
    con = sqlite3.connect(":memory:")
    for s in TABLE:
        con.execute(s)
    results = []
    for cid, cls, q, expected in CASES:
        qrows = con.execute(q.original_sql()).fetchall()
        ok1, d1, _, _ = compare(expected, qrows, 1e-9)
        res = check(con, q, flags, scale=1.0)
        ok2 = res["status"] == "ok"
        results.append((cid, cls, ok1, ok2, d1 if not ok1 else res.get("detail", res.get("reason", ""))))
    # safety case
    cid, q = SAFETY
    res = check(con, q, flags, scale=1.0)
    skipped = res["status"] == "skip" and res.get("reason") == "text_tie"
    results.append((cid, "safety", True, skipped, "" if skipped else f"status={res['status']} {res.get('detail','')}"))
    if verbose:
        for cid, cls, ok1, ok2, d in results:
            print(f"{cid}  {cls:9s}  DBMS-answer={'OK ' if ok1 else 'BAD'}  fold={'OK ' if ok2 else 'FAIL'}  {d}")
    return results


def summarize(results):
    out = {}
    for cls in ("whole", "partition", "collation", "safety"):
        rs = [r for r in results if r[1] == cls]
        out[cls] = (sum(1 for r in rs if r[2] and r[3]), len(rs))
    return out


if __name__ == "__main__":
    print("== correct rules ==")
    res = run(Flags())
    print(summarize(res))
    if "--ablate" in sys.argv:
        variants = {
            "helper ignores WHERE (rule 1 off)": Flags(where_in_helper=False),
            "partition match uses = (rule 2 off)": Flags(null_safe=False),
            "floats rounded to 6 digits (rule 4 off)": Flags(full_precision=False),
            "text literal gets COLLATE (rule 5 off)": Flags(collate_text=True),
            "no text tie check (rule 5b off)": Flags(text_tie_check=False),
        }
        for name, fl in variants.items():
            print(f"\n== {name} ==")
            r = run(fl, verbose=False)
            failing = [c[0] for c in r if not (c[2] and c[3])]
            print("failing cases:", failing or "none")
