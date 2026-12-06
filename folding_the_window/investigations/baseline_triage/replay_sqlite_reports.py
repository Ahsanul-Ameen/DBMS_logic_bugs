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
    with tempfile.TemporaryDirectory() as d:
        sql = setup + "\n.mode quote\nSELECT '@@BEGIN';\n" + query + ";\nSELECT '@@END';\n"
        out = subprocess.run([SQLITE, os.path.join(d, "db")], input=sql, text=True, capture_output=True).stdout
    m = re.search(r"'@@BEGIN'\n(.*?)'@@END'", out, re.S)
    return None if m is None else m.group(1).splitlines()


def main():
    for name, log, start, end in CASES:
        lines = open(os.path.join(RUNS, log), encoding="utf-8-sig", errors="replace").read().split("\n")[start:end]
        setup = "\n".join(l for l in lines if l and not l.startswith(("--", "\t", "java.", "Caused by")))
        first, second = (run(setup, q) for q in compared_queries(lines))
        same = first is not None and second is not None and collections.Counter(first) == collections.Counter(second)
        print(f"{name}: {len(first or [])} rows vs {len(second or [])} rows, same multiset: {same}")
        if not same and first is not None and second is not None:
            a, b = collections.Counter(first), collections.Counter(second)
            print("   only in the first: ", list((a - b).elements())[:4])
            print("   only in the second:", list((b - a).elements())[:4])


if __name__ == "__main__":
    main()
