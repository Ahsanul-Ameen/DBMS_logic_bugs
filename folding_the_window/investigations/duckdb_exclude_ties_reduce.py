"""Reduces the DuckDB EXCLUDE TIES wrong result to a minimal table, and tries neighbouring frames.

The wrong result is intermittent: the same table and the same query are wrong in only some fresh connections.
So "wrong" is measured as a rate over many fresh connections.

    python duckdb_exclude_ties_reduce.py
"""
import duckdb

ROWS = [(3, None), (-2, 'Kz{eqG]x'), (-3, ''), (None, 'b'), (1, None), (-1, None), (3, 'a'), (-3, 'b'),
        (-2, None), (-1, None), (-3, None), (3, None), (-3, None), (1, None), (-2, 'A'), (-3, 'b')]
FRAME = "RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE TIES"
TRIES = 60


def expected_count(rows):
    """COUNT(c1) over: rows with a strictly smaller key, plus the row itself (NULL keys sort last)."""
    out = []
    for i, (c0, c1) in enumerate(rows):
        n = 0
        for j, (d0, d1) in enumerate(rows):
            inside = j == i or (c0 is None and d0 is not None) or (c0 is not None and d0 is not None and d0 < c0)
            n += inside and d1 is not None
        out.append(n)
    return out


def run(rows, frame=FRAME, call="COUNT(c1)", setting=None, con=None):
    own = con is None
    if own:
        con = duckdb.connect()
        if setting:
            con.execute(setting)
        con.execute("CREATE TABLE t(c0 INTEGER, c1 VARCHAR)")
        con.executemany("INSERT INTO t VALUES (?, ?)", rows)
    out = [r[1] for r in con.execute(f"SELECT rowid, {call} OVER (ORDER BY c0 {frame}) FROM t ORDER BY rowid").fetchall()]
    if own:
        con.close()
    return out


def outcomes(rows, frame=FRAME, call="COUNT(c1)", setting=None, tries=TRIES):
    """distinct results over fresh connections -> {result: how often}"""
    seen = {}
    for _ in range(tries):
        try:
            r = tuple(run(rows, frame, call, setting))
        except Exception as e:
            r = ("error: " + str(e).splitlines()[0][:70],)
        seen[r] = seen.get(r, 0) + 1
    return seen


def wrong_rate(rows, tries=TRIES):
    want = tuple(expected_count(rows))
    return sum(n for r, n in outcomes(rows, tries=tries).items() if r != want)


def show(seen):
    return "; ".join("%dx %s" % (n, list(r)) for r, n in sorted(seen.items(), key=lambda kv: -kv[1]))


def main():
    print("DuckDB", duckdb.__version__)
    rows = list(ROWS)
    print("starting table: wrong in %d of %d fresh connections" % (wrong_rate(rows), TRIES))
    changed = True
    while changed:                       # greedy: drop any row whose removal still gives a wrong result sometimes
        changed = False
        for i in range(len(rows)):
            smaller = rows[:i] + rows[i + 1:]
            if smaller and wrong_rate(smaller) > 0:
                rows, changed = smaller, True
                break
    for i in range(len(rows)):           # simplify the values that are left
        for cand in [(1, rows[i][1]), (rows[i][0], 'x'), (1, 'x')]:
            trial = rows[:i] + [cand] + rows[i + 1:]
            if cand != rows[i] and wrong_rate(trial) > 0:
                rows = trial
    print("\nminimal table (c0, c1):", rows)
    print("expected:", expected_count(rows))
    print("engine, %d fresh connections: %s" % (TRIES, show(outcomes(rows))))

    con = duckdb.connect()
    con.execute("CREATE TABLE t(c0 INTEGER, c1 VARCHAR)")
    con.executemany("INSERT INTO t VALUES (?, ?)", rows)
    same = {}
    for _ in range(TRIES):
        r = tuple(run(rows, con=con))
        same[r] = same.get(r, 0) + 1
    print("engine, %d repeats in ONE connection: %s" % (TRIES, show(same)))

    print("\nneighbouring frames, COUNT(c1), %d fresh connections each:" % TRIES)
    for frame in [FRAME,
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES",
                  "GROUPS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES",
                  "ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES",
                  "RANGE BETWEEN 0 PRECEDING AND 0 PRECEDING EXCLUDE TIES",
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND 0 FOLLOWING EXCLUDE TIES",
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING EXCLUDE TIES",
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE GROUP",
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING EXCLUDE CURRENT ROW",
                  "RANGE BETWEEN UNBOUNDED PRECEDING AND 0 PRECEDING"]:
        print("  %-78s %s" % (frame, show(outcomes(rows, frame))))
    print("\nother functions over the failing frame:")
    for call in ["COUNT(*)", "MAX(c1)", "SUM(c0)", "FIRST_VALUE(c1)", "string_agg(c1, ',')"]:
        print("  %-22s %s" % (call, show(outcomes(rows, call=call))))
    print("\nsettings, COUNT(c1), failing frame:")
    for setting in ["SET threads = 1", "PRAGMA disable_optimizer", "PRAGMA debug_window_mode = 'separate'",
                    "PRAGMA debug_window_mode = 'combine'"]:
        print("  %-40s %s" % (setting, show(outcomes(rows, setting=setting))))

    script = ["CREATE TABLE t(c0 INTEGER, c1 VARCHAR);",
              "INSERT INTO t VALUES " + ", ".join(
                  "(%s, %s)" % ("NULL" if a is None else a, "NULL" if b is None else "'%s'" % b) for a, b in rows) + ";",
              f"SELECT rowid, c0, c1, COUNT(c1) OVER (ORDER BY c0 {FRAME}) AS n FROM t ORDER BY rowid;"]
    print("\nminimal script:\n" + "\n".join(script))
    with open(__file__.replace("_reduce.py", "_minimal.sql"), "w") as f:
        f.write("-- DuckDB: COUNT over RANGE ... 0 PRECEDING EXCLUDE TIES is sometimes wrong for tied rows.\n"
                "-- The result varies between runs of this same script. Expected n, in rowid order: %s\n"
                % expected_count(rows) + "\n".join(script) + "\n")


if __name__ == "__main__":
    main()
