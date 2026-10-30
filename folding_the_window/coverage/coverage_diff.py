"""Coverage of the SQLite code that differs between Q and Q' (from the line sets written by coverage.ps1).

    python coverage_diff.py        -> ..\\results\\coverage_sqlite.md

For every oracle:
  setup        lines executed by database generation and helper queries alone (side NONE)
  Q adds       lines executed when the original queries also run, beyond setup
  Q' adds      lines executed when the transformed queries also run, beyond setup
  only Q       lines Q reaches and Q' does not
  only Q'      lines Q' reaches and Q does not
and for the "only" lines, the SQLite source files they are in.
"""
import os, re
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
LINES = os.path.join(HERE, "lines")
SRC = os.path.join(os.path.expanduser("~"), "db_research_tools", "sqlite-jdbc-src", "work", "sqlite3.c")
VERSION = os.path.join(os.path.expanduser("~"), "db_research_tools", "sqlite-cov", "VERSION.txt")
OUT = os.path.join(os.path.dirname(HERE), "results", "coverage_sqlite.md")
ORACLES = ["WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"]


def file_of_line():
    """line number of the amalgamation -> original source file"""
    owner, cur = {}, "(amalgamation)"
    begin = re.compile(r"^/\*{6,} Begin file (\S+) \*")
    cont = re.compile(r"^/\*{6,} Continuing where we left off in (\S+) \*")
    with open(SRC, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f, 1):
            m = begin.match(line) or cont.match(line)
            if m:
                cur = m.group(1)
            owner[n] = cur
    return owner


def load(oracle, side):
    path = os.path.join(LINES, "%s_%s.txt" % (oracle, side))
    if not os.path.exists(path):
        return None
    with open(path) as f:
        return {int(x) for x in f.read().split()}


def top(lines, owner, n=6):
    c = Counter(owner.get(x, "?") for x in lines)
    return ", ".join("%s %d" % kv for kv in c.most_common(n)) or "-"


def main():
    owner = file_of_line()
    version = open(VERSION).read().strip() if os.path.exists(VERSION) else "?"
    out = ["# Coverage of the code that differs between Q and Q' (SQLite)", "",
           "SQLite %s, built with `gcc -O0 --coverage`; measured by `coverage\\coverage.ps1`." % version,
           "Numbers are executed source lines of the SQLite amalgamation.", "",
           "| Oracle | Setup | Q adds | Q' adds | Only Q | Only Q' | Only Q, in window.c | Only Q', in window.c |",
           "|---|---|---|---|---|---|---|---|"]
    detail = ["", "## Where the differing lines are (source file and number of lines)", "",
              "| Oracle | Lines only Q reaches | Lines only Q' reaches |", "|---|---|---|"]
    for o in ORACLES:
        none, q, qp = load(o, "NONE"), load(o, "Q"), load(o, "QPRIME")
        if none is None or q is None or qp is None:
            continue
        only_q, only_qp = q - qp, qp - q
        win = lambda s: sum(1 for x in s if owner.get(x) == "window.c")
        out.append("| %s | %s | %s | %s | %s | %s | %d | %d |" % (
            o.replace("WINDOW_", ""), format(len(none), ","), format(len(q - none), ","),
            format(len(qp - none), ","), format(len(only_q), ","), format(len(only_qp), ","),
            win(only_q), win(only_qp)))
        detail.append("| %s | %s | %s |" % (o.replace("WINDOW_", ""), top(only_q, owner), top(only_qp, owner)))
    text = "\n".join(out + detail) + "\n"
    open(OUT, "w", encoding="utf-8").write(text)
    print(text)


if __name__ == "__main__":
    main()
