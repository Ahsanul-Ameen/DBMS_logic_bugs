"""Coverage of the engine code that differs between Q and Q' (from the line sets written by coverage.sh).

    python3 coverage_diff_linux.py sqlite      -> ../results/coverage_sqlite_linux.md
    python3 coverage_diff_linux.py postgres    -> ../results/coverage_postgres.md

For every oracle:
  setup        lines executed by database generation and helper queries alone (side NONE)
  Q adds       lines executed when the original queries also run, beyond setup
  Q' adds      lines executed when the transformed queries also run, beyond setup
  only Q       lines Q reaches and Q' does not
  only Q'      lines Q' reaches and Q does not
  noise        lines that differ between two runs of side NONE (same seed, nothing changed)
and for the "only" lines, the source files they are in. "Window code" is window.c for SQLite and
nodeWindowAgg.c plus windowfuncs.c for PostgreSQL.
"""
import os, sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
LINES = os.path.join(HERE, "lines_linux")
ENGINES = os.path.join(os.environ.get("FTW_ROOT") or os.path.join("/var/tmp", os.environ.get("USER", ""), "ftw"), "engines")
ORACLES = ["WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"]
CONF = {
    "sqlite": dict(out="coverage_sqlite_linux.md", title="SQLite", version=os.path.join(ENGINES, "sqlite-cov", "VERSION.txt"),
                   window=("window.c",), unit="executed source lines of the SQLite amalgamation"),
    "postgres": dict(out="coverage_postgres.md", title="PostgreSQL", version=os.path.join(ENGINES, "pg-cov", "VERSION.txt"),
                     window=("nodeWindowAgg.c", "windowfuncs.c"), unit="executed source lines of `src/backend`"),
}


def load(engine, oracle, side):
    path = os.path.join(LINES, "%s_%s_%s.txt" % (engine, oracle, side))
    if not os.path.exists(path):
        return None
    with open(path) as f:
        return {x for x in f.read().split("\n") if x and not x.startswith("#")}


def name(key):
    return os.path.basename(key.rsplit(":", 1)[0])


def top(lines, n=6):
    c = Counter(name(x) for x in lines)
    return ", ".join("%s %d" % kv for kv in c.most_common(n)) or "-"


def main(engine):
    conf = CONF[engine]
    version = open(conf["version"]).read().strip() if os.path.exists(conf["version"]) else "?"
    win = lambda s: sum(1 for x in s if name(x) in conf["window"])
    wname = " + ".join(conf["window"])
    out = ["# Coverage of the code that differs between Q and Q' (%s, measured on Linux)" % conf["title"], "",
           "%s, built with `gcc -O0 --coverage` (GCC 15.3.1); measured by `linux/coverage.sh %s`." % (version, engine),
           "Numbers are %s. Noise is the number of lines that differ between two runs of the" % conf["unit"],
           "setup alone; differences below it mean nothing.", "",
           "| Oracle | Setup | Q adds | Q' adds | Only Q | Only Q' | Only Q, in window code | Only Q', in window code | Noise |",
           "|---|---|---|---|---|---|---|---|---|"]
    detail = ["", "Window code: %s." % wname, "", "## Where the differing lines are (source file and number of lines)", "",
              "| Oracle | Lines only Q reaches | Lines only Q' reaches | Noise lines |", "|---|---|---|---|"]
    for o in ORACLES:
        none, q, qp, none_b = (load(engine, o, s) for s in ("NONE", "Q", "QPRIME", "NONE_B"))
        if none is None or q is None or qp is None:
            continue
        only_q, only_qp = q - qp, qp - q
        noise = (none ^ none_b) if none_b is not None else None
        out.append("| %s | %s | %s | %s | %s | %s | %d | %d | %s |" % (
            o.replace("WINDOW_", ""), format(len(none), ","), format(len(q - none), ","),
            format(len(qp - none), ","), format(len(only_q), ","), format(len(only_qp), ","),
            win(only_q), win(only_qp), "not measured" if noise is None else format(len(noise), ",")))
        detail.append("| %s | %s | %s | %s |" % (o.replace("WINDOW_", ""), top(only_q), top(only_qp),
                                                "-" if noise is None else top(noise)))
    text = "\n".join(out + detail) + "\n"
    path = os.path.join(os.path.dirname(HERE), "results", conf["out"])
    open(path, "w", encoding="utf-8").write(text)
    print(text)


if __name__ == "__main__":
    main(sys.argv[1])
