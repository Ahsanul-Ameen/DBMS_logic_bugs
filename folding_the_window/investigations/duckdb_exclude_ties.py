"""Investigation: DuckDB folding finding of 6 October 2026 (DuckDB main, 2.1.0-dev).

    MAX(c1 COLLATE "binary") OVER (ORDER BY c0 DESC RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES)

returned NULL for many rows when selected directly, and a value for every row when selected through a subquery.

This script looks for the same disagreement on random small tables, on whatever DuckDB version is importable:
  direct    SELECT rowid, W FROM t
  wrapped   SELECT s.k, s.w FROM (SELECT rowid AS k, W AS w FROM t WHERE 1=1) AS s
  expected  computed here in Python from the table, straight from the SQL definition of the frame

    python duckdb_exclude_ties.py [trials]
"""
import random, sys
import duckdb


def expected(rows, desc, agg):
    """rows: (rowid, c0, c1). Frame: RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES.
    DuckDB sorts NULL last for ASC and for DESC. For a row r the frame holds every row that sorts strictly
    before r's peer group, plus r itself (the other peers are excluded as ties)."""
    out = {}
    for rid, c0, _ in rows:
        frame = []
        for rid2, d0, d1 in rows:
            if rid2 == rid:
                frame.append(d1)
            elif c0 is None:
                if d0 is not None:              # every non-NULL key sorts before the NULL group
                    frame.append(d1)
            elif d0 is not None and (d0 > c0 if desc else d0 < c0):
                frame.append(d1)
        vals = [v for v in frame if v is not None]
        if agg == "COUNT":
            out[rid] = len(vals)
        elif not vals:
            out[rid] = None
        else:
            out[rid] = max(vals) if agg == "MAX" else min(vals)
    return out


def main(trials):
    print("DuckDB", duckdb.__version__)
    rng = random.Random(2026)
    con = duckdb.connect()
    stats = {"trials": 0, "direct != wrapped": 0, "direct wrong": 0, "wrapped wrong": 0}
    shown = 0
    for _ in range(trials):
        n = rng.randint(3, 35)
        key_type = rng.choice(["INTEGER", "BIGINT", "SMALLINT", "TINYINT"])
        rows = []
        for i in range(n):
            c0 = None if rng.random() < 0.15 else rng.randint(-3, 3)
            c1 = None if rng.random() < rng.choice([0.2, 0.8]) else rng.choice(["Kz{eqG]x", "a", "A", "b", ""])
            rows.append((i, c0, c1))
        con.execute("DROP TABLE IF EXISTS t")
        con.execute(f"CREATE TABLE t(c0 {key_type}, c1 VARCHAR)")
        con.executemany("INSERT INTO t VALUES (?, ?)", [(r[1], r[2]) for r in rows])
        rows = [(rid, c0, c1) for rid, c0, c1 in con.execute("SELECT rowid, c0, c1 FROM t ORDER BY rowid").fetchall()]
        desc = rng.random() < 0.5
        agg = rng.choice(["MAX", "MIN", "COUNT"])
        arg = 'c1 COLLATE "binary"' if agg != "COUNT" and rng.random() < 0.5 else "c1"
        w = (f"{agg}({arg}) OVER (ORDER BY c0{' DESC' if desc else ''} "
             f"RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES)")
        direct = dict(con.execute(f"SELECT t.rowid, {w} FROM t WHERE 1=1").fetchall())
        wrapped = dict(con.execute(
            f"SELECT s.wk0, s.w FROM (SELECT t.rowid AS wk0, {w} AS w FROM t WHERE 1=1) AS s").fetchall())
        want = expected(rows, desc, agg)
        stats["trials"] += 1
        stats["direct != wrapped"] += direct != wrapped
        stats["direct wrong"] += direct != want
        stats["wrapped wrong"] += wrapped != want
        if (direct != wrapped or direct != want or wrapped != want) and shown < 2:
            shown += 1
            print("\n--- example")
            print("rows (rowid, c0, c1):", rows)
            print("window:", w)
            print("direct  :", sorted(direct.items()))
            print("wrapped :", sorted(wrapped.items()))
            print("expected:", sorted(want.items()))
    print()
    for k, v in stats.items():
        print(f"{v:6}  {k}")


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 3000)
