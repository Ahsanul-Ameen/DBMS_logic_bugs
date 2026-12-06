#!/usr/bin/env python3
"""Replay the six SQLite reports of the SQLancer baselines (campaign b24) with the sqlite3 shell.

Each report in runs24/b24_*.txt is followed by SQLancer's log of the database: the statements that built it
and, in comment lines, the queries the oracle compared. This script rebuilds each database in a temporary
file, runs the compared queries and prints both results, so the classification in
results/baseline_classification.md can be checked.

    python3 replay_sqlite_reports.py [path/to/sqlite3]      (default: sqlite3 on PATH)
"""
import collections
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RUNS = os.path.join(HERE, "..", "..", "runs24")
SQLITE = sys.argv[1] if len(sys.argv) > 1 else "sqlite3"

# name, log file, first and last line (0-based, end exclusive) of the database log that follows the report
CASES = [
    ("TLP seed 2", "b24_sqlite3_QUERY_PARTITIONING_seed2_seg1.txt", 220, 353),
    ("TLP seed 4", "b24_sqlite3_QUERY_PARTITIONING_seed4_seg1.txt", 359, 471),
    ("TLP seed 5 (aggregate)", "b24_sqlite3_QUERY_PARTITIONING_seed5_seg1.txt", 80, 1200),
    ("TLP seed 5", "b24_sqlite3_QUERY_PARTITIONING_seed5_seg1.txt", 1419, 1530),
    ("NoREC seed 3", "b24_sqlite3_NoREC_seed3_seg1.txt", 285, 2415),
]


def compared_queries(lines):
    """The two queries the oracle compared, taken from the comment lines of the database log."""
    text = "\n".join(lines)
    m = re.search(r"^-- optimized: (.*);$", text, re.M)
    if m:  # NoREC
        return [m.group(1), re.search(r"^-- unoptimized: (.*);$", text, re.M).group(1)]
    agg = next((l for l in lines if l.startswith("--SELECT")), None)
    if agg:  # TLP on an aggregate: original and the combined partitions
        return [p.lstrip("-").strip() for p in agg.split("\\n")][:2]
    tlp = next((l for l in lines if l.startswith("-- SELECT ALL * FROM")), None)
    if tlp:  # TLP that reports different sizes
        return [p.strip()[3:].rstrip(";") for p in tlp.split("\\n") if p.strip().startswith("-- SELECT")][:2]
    qs = re.findall(r'-- Query: "(.*?)"; It misses', text)  # TLP that reports different contents
    return [qs[1], qs[0]] if len(qs) >= 2 else qs


def run(setup, query):
    """Rows of the query on the rebuilt database, or None and the error if the query fails.

    Setup statements may fail on purpose (SQLancer logs rejected statements too), so errors are allowed while
    the database is built. An error reported on the line of the compared query makes the replay fail.
    """
    head = setup + "\n.mode quote\nSELECT '@@BEGIN';\n"
    query_line = head.count("\n") + 1
    with tempfile.TemporaryDirectory() as d:
        sql = head + query + ";\nSELECT '@@END';\n"
        p = subprocess.run([SQLITE, os.path.join(d, "db")], input=sql, text=True, capture_output=True)
    errors = [e for e in p.stderr.splitlines() if re.search(rf"near line {query_line}\b", e)]
    m = re.search(r"'@@BEGIN'\n(.*?)'@@END'", p.stdout, re.S)
    if errors or m is None:
        return None, errors or ["no output"]
    return m.group(1).splitlines(), None


def main():
    for name, log, start, end in CASES:
        lines = open(os.path.join(RUNS, log), encoding="utf-8-sig", errors="replace").read().split("\n")[start:end]
        setup = "\n".join(l for l in lines if l and not l.startswith(("--", "\t", "java.", "Caused by")))
        (first, err1), (second, err2) = (run(setup, q) for q in compared_queries(lines))
        if first is None or second is None:
            print(f"{name}: replay failed: {err1 or err2}")
            continue
        if name.startswith("NoREC"):
            # NoREC compares the number of rows of the optimized query with the SUM of the unoptimized one
            count = 0 if second[0] == "NULL" else int(float(second[0]))
            print(f"{name}: {len(first)} rows vs count {count}, same: {len(first) == count}")
            continue
        a, b = collections.Counter(first), collections.Counter(second)
        print(f"{name}: {len(first)} rows vs {len(second)} rows, same multiset: {a == b}")
        if a != b:
            print("   only in the first: ", list((a - b).elements())[:4])
            print("   only in the second:", list((b - a).elements())[:4])


if __name__ == "__main__":
    main()
