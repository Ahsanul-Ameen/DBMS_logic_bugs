"""
Window-function folding oracle (whole-table and partition classes), SQLite backend.

Idea (CODDTest-style constant folding, extended to window functions):
  Q  : SELECT k, <expr containing window W> FROM t [WHERE phi]
  H  : helper query that evaluates W on the same table state and the same WHERE
  Q' : Q with every W replaced by the value(s) H returned
On a fixed database state Q and Q' must return the same rows (matched on the
unique key k). Any difference is either an oracle flaw (false alarm) or a DBMS bug.

Classes handled here
  whole     : OVER ()  or  OVER (ORDER BY x <full frame>)       -> one literal
  partition : OVER (PARTITION BY p1[, p2 ...] [ORDER BY x <full frame>])
                                                                  -> CASE on p, null-safe

Rule switches (Flags) exist so each safety rule can be turned off to measure the
false alarms a naive rule would cause.
"""
import math
import random
import re
import sqlite3
import time
from dataclasses import dataclass, field

# ----------------------------------------------------------------------------
# Flags: the correct rules are the defaults; each flag can be flipped to "naive"
# ----------------------------------------------------------------------------


@dataclass
class Flags:
    where_in_helper: bool = True    # rule 1: helper query keeps Q's WHERE
    null_safe: bool = True          # rule 2: partition match uses IS, not =
    full_precision: bool = True     # rule 4: floats folded with repr() (round trip)
    collate_text: bool = False      # rule 5: naive variant wraps text literal in COLLATE <col>
    text_tie_check: bool = True     # rule 5b: drop MIN/MAX(text) when the extreme value is not unique under the collation
    float_tolerance: bool = True    # compare floats with a justified tolerance (False = bit-exact)
    tiebreak: bool = True           # tie-sensitive class: append the row key k to ORDER BY in Q and H


TOL_REL = 1e-12   # tolerance = TOL_REL * (1 + sum of |numeric values| in the table)
# Justification: summing n doubles in a different order changes the result by at most
# n * eps * sum|x|, with eps = 1.1e-16 and n <= 40 here, i.e. <= 4.4e-15 * sum|x|.
# 1e-12 leaves a margin of about 200x and is still far below any real wrong value.

# ----------------------------------------------------------------------------
# Literals
# ----------------------------------------------------------------------------


def lit(v, flags=None, collate=None):
    """Render a Python value read from the DBMS as a typed SQL literal."""
    flags = flags or Flags()
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "1" if v else "0"
    if isinstance(v, int):
        return f"({v})" if v < 0 else str(v)
    if isinstance(v, float):
        if math.isinf(v):
            s = "9e999" if v > 0 else "-9e999"
        else:
            s = repr(v) if flags.full_precision else ("%.6g" % v)
            if "." not in s and "e" not in s and "n" not in s:
                s += ".0"      # keep the REAL type
        return f"({s})"
    if isinstance(v, str):
        s = "'" + v.replace("'", "''") + "'"
        if collate and flags.collate_text:
            s += f" COLLATE {collate}"
        return f"({s})"
    if isinstance(v, (bytes, bytearray)):
        return "(x'" + bytes(v).hex() + "')"
    raise TypeError(type(v))


# ----------------------------------------------------------------------------
# Query model
# ----------------------------------------------------------------------------

FULL_FRAMES = ("ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING",
               "RANGE BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING")


@dataclass
class Win:
    fn: str                     # COUNT, SUM, AVG, MIN, MAX, TOTAL
    arg: str | None             # column name, or None for COUNT(*)
    part: list = field(default_factory=list)   # PARTITION BY expressions
    order: str | None = None    # ORDER BY text (without the keyword)
    frame: str | None = None    # one of FULL_FRAMES when ORDER BY is present
    text_col: str | None = None  # set for MIN/MAX over a text column
    coll: str | None = None     # that column's collation
    kind: str | None = None     # "row" (row-dependent) or "tie" (tie-sensitive); None = whole/partition

    def sql(self, tiebreak=True):
        a = "*" if self.arg is None else self.arg
        over = []
        if self.part:
            over.append("PARTITION BY " + ", ".join(self.part))
        if self.order:
            order = self.order
            if self.kind == "tie" and tiebreak:
                order += ", k"          # tiebreaker rule: the unique key fixes the order of tied rows
            over.append("ORDER BY " + order)
        if self.frame:
            over.append(self.frame)
        return f"{self.fn}({a}) OVER ({' '.join(over)})"

    @property
    def cls(self):
        return self.kind or ("partition" if self.part else "whole")


@dataclass
class Query:
    windows: list
    exprs: list                 # templates with {0}, {1} standing for the windows
    where: str | None = None

    def sql(self, repl):
        sel = ", ".join(["k"] + [e.format(*repl) for e in self.exprs])
        s = f"SELECT {sel} FROM t"
        if self.where:
            s += f" WHERE {self.where}"
        return s

    def original_sql(self, tiebreak=True):
        return self.sql([f"({w.sql(tiebreak)})" for w in self.windows])


class Skip(Exception):
    """The oracle declines to test this query (a safety condition does not hold)."""


# ----------------------------------------------------------------------------
# Folding
# ----------------------------------------------------------------------------


def fold_window(con, q, w, flags):
    """Return the SQL expression that replaces window w in Q'."""
    where = f" WHERE {q.where}" if (q.where and flags.where_in_helper) else ""
    if w.kind in ("row", "tie"):
        # one value per row: look it up by the unique, non-NULL key k
        rows = con.execute(f"SELECT k, {w.sql(flags.tiebreak)} FROM t{where}").fetchall()
        if not rows:
            return "NULL"
        _tie_check(con, q, w, [v for _, v in rows], flags, where)
        arms = " ".join(f"WHEN {lit(k)} THEN {lit(v, flags, w.coll)}" for k, v in rows)
        return f"(CASE k {arms} ELSE NULL END)"
    if not w.part:
        rows = con.execute(f"SELECT {w.sql()} FROM t{where} LIMIT 1").fetchall()
        v = rows[0][0] if rows else None
        _tie_check(con, q, w, [v], flags, where)
        return lit(v, flags, w.coll)

    pe = ", ".join(w.part)
    rows = con.execute(f"SELECT {pe}, {w.sql()} FROM t{where}").fetchall()
    arms = {}
    for r in rows:
        key, v = tuple(r[:-1]), r[-1]
        if key not in arms:
            arms[key] = v
    if not arms:
        return "NULL"
    _tie_check(con, q, w, list(arms.values()), flags, where)
    op = "IS" if flags.null_safe else "="
    parts = []
    for key, v in arms.items():
        cond = " AND ".join(f"({p}) {op} {lit(k)}" for p, k in zip(w.part, key))
        parts.append(f"WHEN {cond} THEN {lit(v, flags, w.coll)}")
    return "(CASE " + " ".join(parts) + " ELSE NULL END)"


def _tie_check(con, q, w, values, flags, where):
    """Rule 5b: MIN/MAX over a collated text column returns *a* value among those that
    compare equal under the collation; which one is not defined, so Q and H may differ
    legitimately. Drop the query if the extreme value is not unique byte-wise."""
    if not (flags.text_tie_check and w.text_col and w.coll and w.coll != "BINARY"):
        return
    c = w.text_col
    for v in {x for x in values if isinstance(x, str)}:
        cond = f"{c} = ?"
        if q.where and flags.where_in_helper:
            cond += f" AND ({q.where})"
        n = con.execute(f"SELECT COUNT(DISTINCT {c} COLLATE BINARY) FROM t WHERE {cond}", (v,)).fetchone()[0]
        if n > 1:
            raise Skip("text_tie")


# ----------------------------------------------------------------------------
# Comparison
# ----------------------------------------------------------------------------


def compare(a_rows, b_rows, tol):
    """Compare two result sets matched on key (first column). Returns
    (ok, detail, float_cells, float_cells_not_bit_equal)."""
    fc = fn = 0
    da, db = {}, {}
    for r in a_rows:
        da.setdefault(r[0], []).append(r)
    for r in b_rows:
        db.setdefault(r[0], []).append(r)
    if sorted(map(repr, da)) != sorted(map(repr, db)) or len(a_rows) != len(b_rows):
        return False, f"row set differs: {len(a_rows)} vs {len(b_rows)} rows", fc, fn
    for k in da:
        if len(da[k]) != 1 or len(db[k]) != 1:
            return False, f"duplicate key {k!r}", fc, fn
        ra, rb = da[k][0], db[k][0]
        for i, (x, y) in enumerate(zip(ra, rb)):
            if x is None or y is None:
                if x is not y:
                    return False, f"k={k!r} col {i}: {x!r} vs {y!r}", fc, fn
                continue
            if type(x) is not type(y):
                return False, f"k={k!r} col {i}: type {type(x).__name__}={x!r} vs {type(y).__name__}={y!r}", fc, fn
            if isinstance(x, float):
                fc += 1
                if x == y:
                    continue
                fn += 1
                if abs(x - y) > tol:
                    return False, f"k={k!r} col {i}: {x!r} vs {y!r} (tol {tol:.3g})", fc, fn
            elif x != y:
                return False, f"k={k!r} col {i}: {x!r} vs {y!r}", fc, fn
    return True, "", fc, fn


# ----------------------------------------------------------------------------
# One oracle check
# ----------------------------------------------------------------------------


def check(con, q, flags, scale=1.0):
    """Run Q, fold, run Q'. Returns a dict describing the outcome."""
    out = {"q": q.original_sql(flags.tiebreak), "status": None}
    t0 = time.perf_counter()
    try:
        qrows = con.execute(out["q"]).fetchall()
    except sqlite3.Error as e:
        out.update(status="skip", reason=f"q_error: {e}")
        return out
    t1 = time.perf_counter()
    try:
        folded = [fold_window(con, q, w, flags) for w in q.windows]
    except Skip as e:
        out.update(status="skip", reason=str(e))
        return out
    except sqlite3.Error as e:
        out.update(status="skip", reason=f"h_error: {e}")
        return out
    out["qp"] = q.sql(folded)
    try:
        prows = con.execute(out["qp"]).fetchall()
    except sqlite3.Error as e:
        out.update(status="mismatch", kind="folded_error", detail=str(e))
        return out
    t2 = time.perf_counter()
    tol = TOL_REL * scale if flags.float_tolerance else 0.0
    ok, detail, fc, fn = compare(qrows, prows, tol)
    out.update(status="ok" if ok else "mismatch", kind=None if ok else "result_diff",
               detail=detail, float_cells=fc, float_inexact=fn,
               t_q=t1 - t0, t_oracle=t2 - t0, rows=len(qrows))
    out.update(plan_info(con, out["q"], "q"))
    out.update(plan_info(con, out["qp"], "qp"))
    return out


def plan_info(con, sql, tag):
    """Query plan (EXPLAIN QUERY PLAN, numbers stripped) and number of VDBE instructions."""
    try:
        plan = tuple(re.sub(r"\d+", "N", r[3]) for r in con.execute("EXPLAIN QUERY PLAN " + sql))
        ops = len(con.execute("EXPLAIN " + sql).fetchall())
    except sqlite3.Error:
        return {}
    return {f"plan_{tag}": plan, f"ops_{tag}": ops}


# ----------------------------------------------------------------------------
# Random database
# ----------------------------------------------------------------------------

COLLATIONS = ["BINARY", "NOCASE", "RTRIM"]
TEXT_POOL = ["a", "A", "b", "B", "b ", "ab", "Ab", "z", "", "B "]


@dataclass
class DB:
    script: list
    g2_coll: str
    t1_coll: str
    scale: float


def gen_db(rng, large=False):
    g2c, t1c = rng.choice(COLLATIONS), rng.choice(COLLATIONS)
    n = rng.choice([0, 1, 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 40])
    if large and rng.random() < 0.5:          # "large" mode: half of the tables have 100-300 rows
        n = rng.randint(100, 300)
    mode = rng.choice(["dec", "dec", "tiny", "wide"])
    rpool = {
        "dec": [round(rng.uniform(-100, 100), 2) for _ in range(6)],
        "tiny": [0.1, 0.2, 0.3, 0.7, -0.1, 1.1, 2.2, 0.0, -0.0],
        "wide": [1e15, -1e15, 1.0, 0.5, 1e-9, 123456.789, -3.3333333333333335, 0.1],
    }[mode]
    script = [f"CREATE TABLE t(k INTEGER PRIMARY KEY, g1 INTEGER, g2 TEXT COLLATE {g2c}, "
              f"i1 INTEGER, r1 REAL, t1 TEXT COLLATE {t1c})"]
    keys = rng.sample(range(-50, 200 if n <= 250 else 400), n)
    sum_abs = 0.0

    def nul(v, p=0.2):
        return None if rng.random() < p else v

    for k in keys:
        g1 = nul(rng.randint(0, 2))
        g2 = nul(rng.choice(TEXT_POOL))
        i1 = nul(rng.randint(-5, 5))
        r1 = nul(rng.choice(rpool) if rng.random() < 0.7 else round(rng.uniform(-100, 100), 2))
        t1 = nul(rng.choice(TEXT_POOL))
        sum_abs += abs(r1 or 0.0)
        script.append(f"INSERT INTO t VALUES ({k}, {lit(g1)}, {lit(g2)}, {lit(i1)}, {lit(r1)}, {lit(t1)})")
    if rng.random() < 0.4:
        script.append(rng.choice(["CREATE INDEX ix ON t(g1)", "CREATE INDEX ix ON t(g2)",
                                  "CREATE INDEX ix ON t(i1)", "CREATE INDEX ix ON t(g1, g2)",
                                  "CREATE INDEX ix ON t(r1)"]))
    if rng.random() < 0.15:
        script.append("ANALYZE")
    return DB(script, g2c, t1c, 1.0 + sum_abs + 10 * n)


def open_db(db):
    con = sqlite3.connect(":memory:")
    for s in db.script:
        con.execute(s)
    return con


# ----------------------------------------------------------------------------
# Random query
# ----------------------------------------------------------------------------

NUM_COLS = ["i1", "r1", "g1"]
TXT_COLS = ["g2", "t1"]
PARTS = [["g1"], ["g1"], ["g2"], ["g2"], ["g1", "g2"], ["(i1 % 2)"], ["(i1 > 0)"], ["lower(g2)"],
         ["r1"], ["g1", "(i1 % 3)"]]
WHERES = [None, None, "i1 > 0", "i1 IS NOT NULL", "g1 IS NULL", "g1 = 1 OR i1 < 0", "g2 = 'a'",
          "r1 > 0", "k % 2 = 0", "g1 IN (0, 1)", "NOT (i1 >= 2)", "t1 IS NOT NULL AND g2 IS NOT NULL"]
NUM_T = ["{0}", "{0} + 1", "{0} * 2", "COALESCE({0}, -1)", "typeof({0})", "({0}) IS NULL", "{0} > 0",
         "{C} - {0}", "{C} = {0}", "CASE WHEN {C} > {0} THEN 1 ELSE 0 END", "CAST({0} AS INTEGER)",
         "abs({0})", "round({0}, 2)"]
TXT_T = ["{0}", "{0} = 'a'", "{0} = {C}", "{0} < 'b'", "length({0})", "typeof({0})", "upper({0})",
         "({0}) IS NULL", "{0} || 'x'", "{C} < {0}"]


ORDER_ANY = ["i1", "r1", "g1", "g2", "t1"]          # columns with ties
ORDER_NUM = ["i1", "r1", "g1"]                      # numeric, for RANGE frames with an offset
DIRS = ["", " DESC", " DESC NULLS LAST", " NULLS FIRST"]
ROW_FRAMES = [None, None, "RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW",
              "RANGE BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING",
              "GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW", "GROUPS BETWEEN CURRENT ROW AND 1 FOLLOWING"]
OFFSET_FRAMES = ["RANGE BETWEEN 1 PRECEDING AND 1 FOLLOWING", "RANGE BETWEEN 2 PRECEDING AND CURRENT ROW",
                 "RANGE BETWEEN CURRENT ROW AND 1 FOLLOWING"]
ROWS_FRAMES = ["ROWS BETWEEN 1 PRECEDING AND CURRENT ROW", "ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW",
               "ROWS BETWEEN CURRENT ROW AND 2 FOLLOWING", "ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING"]
AGGS = ["COUNT", "SUM", "AVG", "MIN", "MAX", "TOTAL"]


def _value_arg(rng, db):
    """A column argument; returns (arg, text_col, coll) where text_col/coll are set for text columns."""
    if rng.random() < 0.3:
        col = rng.choice(TXT_COLS)
        return col, col, (db.g2_coll if col == "g2" else db.t1_coll)
    return rng.choice(NUM_COLS + ["k"]), None, None


def gen_row_window(rng, db):
    """Row-dependent: one value per row, but determined even when ORDER BY has ties (peers get one value,
    or the ORDER BY is the unique key)."""
    part = list(rng.choice(PARTS)) if rng.random() < 0.5 else []
    family = rng.choice(["rank", "rank", "running", "running", "offset", "unique"])
    if family == "rank":
        fn = rng.choice(["RANK", "DENSE_RANK", "PERCENT_RANK", "CUME_DIST"])
        return Win(fn, "", part, rng.choice(ORDER_ANY) + rng.choice(DIRS), None, kind="row"), False
    if family in ("running", "offset"):
        fn = rng.choice(AGGS)
        arg, tcol, coll = (None, None, None) if (fn == "COUNT" and rng.random() < 0.4) else _value_arg(rng, db)
        if arg in TXT_COLS and fn in ("SUM", "AVG", "TOTAL"):
            arg, tcol, coll = "i1", None, None
        if family == "running":
            order, frame = rng.choice(ORDER_ANY) + rng.choice(DIRS), rng.choice(ROW_FRAMES)
        else:
            order, frame = rng.choice(ORDER_NUM) + rng.choice(["", " DESC"]), rng.choice(OFFSET_FRAMES)
        is_text = fn in ("MIN", "MAX") and tcol is not None
        return Win(fn, arg, part, order, frame, tcol if is_text else None, coll if is_text else None, kind="row"), is_text
    # "unique": ORDER BY the key, so even order-dependent functions are determined
    order = "k" + rng.choice(["", " DESC"])
    w, is_text = _order_dependent(rng, db, part, order)
    w.kind = "row"
    return w, is_text


def _order_dependent(rng, db, part, order):
    fn = rng.choice(["ROW_NUMBER", "NTILE", "LAG", "LEAD", "FIRST_VALUE", "LAST_VALUE", "NTH_VALUE", "AGG_ROWS"])
    if fn == "ROW_NUMBER":
        return Win("ROW_NUMBER", "", part, order), False
    if fn == "NTILE":
        return Win("NTILE", str(rng.randint(2, 4)), part, order), False
    arg, tcol, coll = _value_arg(rng, db)
    if fn in ("LAG", "LEAD"):
        a = arg if rng.random() < 0.6 else f"{arg}, {rng.randint(1, 3)}"
        return Win(fn, a, part, order), tcol is not None
    if fn in ("FIRST_VALUE", "LAST_VALUE"):
        return Win(fn, arg, part, order, rng.choice([None] + ROWS_FRAMES)), tcol is not None
    if fn == "NTH_VALUE":
        return Win(fn, f"{arg}, {rng.randint(1, 3)}", part, order, rng.choice([None] + ROWS_FRAMES)), tcol is not None
    agg = rng.choice(AGGS)
    if agg == "COUNT" and rng.random() < 0.4:
        arg, tcol, coll = None, None, None
    if arg in TXT_COLS and agg in ("SUM", "AVG", "TOTAL"):
        arg, tcol, coll = "i1", None, None
    is_text = agg in ("MIN", "MAX") and tcol is not None
    return Win(agg, arg, part, order, rng.choice(ROWS_FRAMES), tcol if is_text else None,
               coll if is_text else None), is_text


def gen_tie_window(rng, db):
    """Tie-sensitive: the value depends on the order of tied rows; the tiebreaker rule appends k to ORDER BY."""
    part = list(rng.choice(PARTS)) if rng.random() < 0.5 else []
    w, is_text = _order_dependent(rng, db, part, rng.choice(ORDER_ANY) + rng.choice(DIRS))
    w.kind = "tie"
    return w, is_text


def gen_window(rng, db, cls):
    if cls == "row":
        return gen_row_window(rng, db)
    if cls == "tie":
        return gen_tie_window(rng, db)
    part = list(rng.choice(PARTS)) if cls == "partition" else []
    order = frame = None
    if rng.random() < 0.35:
        col = rng.choice(["i1", "r1", "g1", "g2", "t1", "k"])
        order = col + rng.choice(["", " DESC", " DESC NULLS LAST", " NULLS FIRST"])
        frame = rng.choice(FULL_FRAMES)
    if rng.random() < 0.25:
        col = rng.choice(TXT_COLS)
        fn = rng.choice(["MIN", "MAX", "MIN", "MAX", "COUNT"])
        coll = db.g2_coll if col == "g2" else db.t1_coll
        if fn == "COUNT":
            return Win(fn, col, part, order, frame), False
        return Win(fn, col, part, order, frame, text_col=col, coll=coll), True
    fn = rng.choice(["COUNT", "COUNT", "SUM", "AVG", "MIN", "MAX", "TOTAL"])
    if fn == "COUNT" and rng.random() < 0.5:
        return Win("COUNT", None, part, order, frame), False
    return Win(fn, rng.choice(NUM_COLS), part, order, frame), False


def gen_query(rng, db, cls):
    nw = rng.choice([1, 1, 1, 2])
    wins, exprs = [], []
    for i in range(nw):
        w, is_text = gen_window(rng, db, cls)
        wins.append(w)
        if is_text:
            t = rng.choice(TXT_T).replace("{C}", rng.choice(TXT_COLS))
        else:
            t = rng.choice(NUM_T).replace("{C}", rng.choice(NUM_COLS))
        exprs.append(t.replace("{0}", "{%d}" % i))
    return Query(wins, exprs, rng.choice(WHERES))
