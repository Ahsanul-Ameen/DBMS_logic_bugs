"""Statistics over seeds: Mann-Whitney U, Vargha-Delaney A12 and Holm correction.

Pure Python 3 (no scipy), so it runs anywhere the rest of the repository runs.

    python3 mwu.py ablation  <path to whole_partition_oracle/results/ablation_summary.json>
    python3 mwu.py firsthour <path to folding_the_window/runs24>
    python3 mwu.py all       <ablation_summary.json> <runs24>

Each analysis writes a Markdown table and a LaTeX table to results/ next to this script.

Method (Arcuri and Briand, ICSE 2011, "A practical guide for using statistical tests to assess
randomized algorithms in software engineering"):
  * Mann-Whitney U, two-sided. With n1 + n2 small (5 or 10 seeds per group here) the p-value is exact:
    all C(n1 + n2, n1) ways of splitting the pooled values are enumerated, using mid-ranks for ties, so
    ties are handled without an approximation. Larger samples fall back to the normal approximation with
    tie correction.
  * Vargha-Delaney A12 = P(X > Y) + 0.5 * P(X = Y), the probability that a run of group X gives a larger
    value than a run of group Y. 0.5 means no difference; 1.0 means every X run beats every Y run.
  * Holm-Bonferroni across all comparisons of one analysis, so the family-wise error rate stays at 5%.

Note on 5 against 5 (the runs24 data): the smallest two-sided p-value that is possible at all is 2 / C(10, 5) = 0.0079,
so after Holm correction over m comparisons no result can be smaller than m * 0.0079 for the first one.
"""
import glob
import itertools
import json
import math
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "results")
EXACT_LIMIT = 200_000          # enumerate splits exactly up to this many


# ---------------------------------------------------------------- statistics

def midranks(values):
    """Ranks 1..n of the values, ties get the mean of the ranks they span."""
    order = sorted(range(len(values)), key=lambda i: values[i])
    ranks = [0.0] * len(values)
    i = 0
    while i < len(order):
        j = i
        while j + 1 < len(order) and values[order[j + 1]] == values[order[i]]:
            j += 1
        r = (i + j) / 2 + 1
        for k in range(i, j + 1):
            ranks[order[k]] = r
        i = j + 1
    return ranks


def mann_whitney(x, y):
    """Two-sided Mann-Whitney U test. Returns (U of x, p-value, method)."""
    n1, n2 = len(x), len(y)
    pooled = list(x) + list(y)
    ranks = midranks(pooled)
    r1 = sum(ranks[:n1])
    u = r1 - n1 * (n1 + 1) / 2
    mean = n1 * n2 / 2
    if len(set(pooled)) == 1:
        return u, 1.0, "all values equal"
    if math.comb(n1 + n2, n1) <= EXACT_LIMIT:
        # exact conditional distribution of U given the observed ranks (ties included)
        dev = abs(u - mean)
        hits = total = 0
        for idx in itertools.combinations(range(n1 + n2), n1):
            uu = sum(ranks[i] for i in idx) - n1 * (n1 + 1) / 2
            total += 1
            if abs(uu - mean) >= dev - 1e-9:
                hits += 1
        return u, hits / total, "exact"
    n = n1 + n2
    ties = Counter(pooled).values()
    var = n1 * n2 / 12 * ((n + 1) - sum(t ** 3 - t for t in ties) / (n * (n - 1)))
    z = (abs(u - mean) - 0.5) / math.sqrt(var)            # continuity correction
    p = math.erfc(max(z, 0) / math.sqrt(2))
    return u, min(1.0, p), "normal approx."


def a12(x, y):
    """Vargha-Delaney A12: probability that a value from x is larger than one from y (ties count half)."""
    gt = sum(1 for a in x for b in y if a > b)
    eq = sum(1 for a in x for b in y if a == b)
    return (gt + 0.5 * eq) / (len(x) * len(y))


def magnitude(a):
    """Vargha and Delaney's thresholds on |A12 - 0.5|."""
    d = abs(a - 0.5)
    return "negligible" if d < 0.06 else "small" if d < 0.14 else "medium" if d < 0.21 else "large"


def holm(pvalues):
    """Holm-Bonferroni adjusted p-values, in the input order."""
    m = len(pvalues)
    order = sorted(range(m), key=lambda i: pvalues[i])
    adj, running = [0.0] * m, 0.0
    for k, i in enumerate(order):
        running = max(running, min(1.0, (m - k) * pvalues[i]))
        adj[i] = running
    return adj


def compare(rows):
    """rows: list of dicts with 'x' and 'y' value lists. Adds u, p, method, a12, effect, p_holm."""
    for r in rows:
        r["u"], r["p"], r["method"] = mann_whitney(r["x"], r["y"])
        r["a12"] = a12(r["x"], r["y"])
        r["effect"] = magnitude(r["a12"])
    for r, ph in zip(rows, holm([r["p"] for r in rows])):
        r["p_holm"] = ph
    return rows


def fmt_p(p):
    return "1" if p >= 0.9995 else "%.3f" % p if p >= 0.001 else "%.1e" % p


def write_tables(name, title, intro, xlabel, ylabel, rows, extra_cols=()):
    os.makedirs(OUT, exist_ok=True)
    head = ["Comparison"] + [c for c, _ in extra_cols] + [
        "%s (per seed)" % xlabel, "%s (per seed)" % ylabel, "U", "p", "p (Holm)", "A12", "Effect"]
    md = ["# " + title, "", "Generated by `stats/mwu.py`.", "", intro, "",
          "| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    tex = ["% " + title + ". Generated by stats/mwu.py",
           "\\begin{tabular}{l" + "l" * len(extra_cols) + "llrrrl}\\hline",
           " & ".join(["Comparison"] + [c for c, _ in extra_cols] +
                      [xlabel, ylabel, "$p$", "$p$ (Holm)", "$A_{12}$", "Effect"]) + " \\\\\\hline"]
    for r in rows:
        xs, ys = ", ".join(str(v) for v in r["x"]), ", ".join(str(v) for v in r["y"])
        md.append("| " + " | ".join([r["label"]] + [str(r[k]) for _, k in extra_cols] + [
            xs, ys, "%g" % r["u"], fmt_p(r["p"]), fmt_p(r["p_holm"]), "%.2f" % r["a12"], r["effect"]]) + " |")
        tex.append(" & ".join([r["label"].replace("_", "\\_")] + [str(r[k]).replace("_", "\\_") for _, k in extra_cols] + [
            xs, ys, fmt_p(r["p"]), fmt_p(r["p_holm"]), "%.2f" % r["a12"], r["effect"]]) + " \\\\")
    tex.append("\\hline\\end{tabular}")
    methods = Counter(r["method"] for r in rows)
    md += ["", "p-values: two-sided Mann-Whitney U (%s); Holm correction over the %d comparisons in this table. "
           "A12 is the probability that a seed of the first group gives a larger value than a seed of the second."
           % (", ".join("%s: %d" % kv for kv in methods.items()), len(rows))]
    for ext, text in (("md", md), ("tex", tex)):
        path = os.path.join(OUT, "%s.%s" % (name, ext))
        with open(path, "w", encoding="utf-8") as f:
            f.write("\n".join(text) + "\n")
        print("written:", path)
    print("\n".join(md))


# ---------------------------------------------------------------- analysis 1: rule ablation

def ablation(path):
    """Noshin's rule ablation (SQLite prototype): false alarms per seed, one rule switched off vs all rules on.

    The per-seed value is the row's `false_alarms` field: mismatches minus the instances of the SQLite
    collation bug triaged in results/triage.json (RC1), which make_report.py also subtracts from the
    rule-off runs that regenerate the same queries. Older summaries without the field fall back to
    compared - ok, i.e. every mismatch."""
    data = json.load(open(path, encoding="utf-8"))
    per = defaultdict(dict)                       # (variant, class) -> {seed: count}
    for r in data:
        if r.get("large"):
            continue
        fa = r["false_alarms"] if "false_alarms" in r else r["compared"] - r["ok"]
        per[(r["variant"], r["cls"])][r["seed"]] = fa
    rows = []
    for cls in ("whole", "partition"):
        base = per[("correct rules", cls)]
        for (variant, c), seeds in sorted(per.items()):
            if c != cls or variant == "correct rules":
                continue
            if cls == "whole" and variant.startswith("rule 2 off"):
                continue                          # rule 2 is about partitions; it does not apply to OVER ()
            if not any(seeds.values()):
                continue
            if variant.startswith("tolerance off"):
                continue                          # not a rule; identical to all-rules-on here
            s = sorted(set(seeds) & set(base))
            rows.append({"label": variant, "cls": cls,
                         "x": [seeds[k] for k in s], "y": [base[k] for k in s]})
    compare(rows)
    n = len({k for row in rows for k in range(len(row["x"]))})
    write_tables("statistics_ablation", "Rule ablation: false alarms per seed, rule off vs all rules on",
                 "SQLite prototype for the whole-table and partition classes (`whole_partition_oracle/`), "
                 f"{n} seeds x 3,000 queries per class, small tables. Value per seed: false alarms "
                 "(`false_alarms` in `results/ablation_summary.json`), i.e. mismatches minus the triaged "
                 "instances of the SQLite collation bug RC1 (`results/triage.json`).",
                 "Rule off", "All rules on", rows, extra_cols=(("Class", "cls"),))
    return rows


# ---------------------------------------------------------------- analysis 2: first hour, oracles vs baselines

STATS_LINE = re.compile(r"^\s*(\d+)\s+(\S+) (\S+) \| (.*)$")
STATS_HEAD = re.compile(r"summary \((\d+) s\)")


def window_first_hour(runs):
    """Per (engine, window oracle, seed): number of distinct mismatch categories first seen in the first hour."""
    segs = defaultdict(list)
    for p in glob.glob(os.path.join(runs, "c24_*_seg*.stats.txt")):
        m = re.match(r"c24_(sqlite3|postgres|duckdb)_(WINDOW_\w+)_seed(\d+)_seg(\d+)\.stats\.txt", os.path.basename(p))
        if m:
            segs[(m.group(1), m.group(2), int(m.group(3)))].append((int(m.group(4)), p))
    out = {}
    for key, files in segs.items():
        offset, first = 0, {}
        for _, p in sorted(files):
            secs = 0
            for line in open(p, encoding="utf-8-sig", errors="replace"):
                h = STATS_HEAD.search(line)
                if h:
                    secs = int(h.group(1))
                m = STATS_LINE.match(line.rstrip())
                if m and m.group(4).startswith("FIRST SEEN | "):
                    first.setdefault(m.group(4)[len("FIRST SEEN | "):], offset + int(m.group(1)))
            offset += secs
        out[key] = sum(1 for t in first.values() if t <= 3600)
    return out


def baseline_reports(runs):
    """Per (engine, baseline oracle, seed): oracle reports in its 1-hour run (unexpected errors excluded),
    using the same rule as aggregate24.py to tell the two apart."""
    out = Counter()
    seen = set()
    for p in glob.glob(os.path.join(runs, "b24_*_seg*.txt")):
        m = re.match(r"b24_(sqlite3|postgres|duckdb)_(\w+)_seed(\d+)_seg(\d+)\.txt", os.path.basename(p))
        if not m or p.endswith(".stats.txt"):
            continue
        key = (m.group(1), m.group(2), int(m.group(3)))
        seen.add(key)
        text = open(p, encoding="utf-8-sig", errors="replace").read().split("\n")
        for i, line in enumerate(text):
            if line.startswith("java.lang.AssertionError") and \
                    "SQLQueryAdapter.checkException" not in "".join(text[i + 1:i + 3]):
                out[key] += 1
    return {k: out[k] for k in seen}


def firsthour(runs):
    """Equal-time comparison: each window oracle's first hour against each baseline's 1-hour run.

    The baselines ran 1 hour per seed and the window oracles 24 hours, so comparing totals would compare
    24 hours with 1. Here both sides get the same hour. The metric is coarse on purpose, because it is the
    only one both sides record: the window oracles log when each mismatch category is first seen, and the
    baselines log each report. A report is an oracle saying 'these results must agree and do not'; it is
    not a confirmed bug on either side."""
    win, base = window_first_hour(runs), baseline_reports(runs)
    rows = []
    for engine in ("sqlite3", "postgres", "duckdb"):
        oracles = sorted({o for (e, o, _) in win if e == engine})
        baselines = sorted({o for (e, o, _) in base if e == engine})
        for o in oracles:
            for b in baselines:
                s = sorted({k for (e, oo, k) in win if e == engine and oo == o} &
                           {k for (e, bb, k) in base if e == engine and bb == b})
                rows.append({"label": "%s vs %s" % (o.replace("WINDOW_", ""), b), "engine": engine,
                             "x": [win[(engine, o, k)] for k in s], "y": [base[(engine, b, k)] for k in s]})
    compare(rows)
    write_tables("statistics_first_hour", "Equal time: window oracles' first hour vs the SQLancer baselines' hour",
                 "Value per seed: for a window oracle, the number of distinct mismatch categories first seen "
                 "within its first hour (`runs24/c24_*.stats.txt`, FIRST SEEN lines); for a baseline, the "
                 "number of oracle reports in its 1-hour run (`runs24/b24_*.txt`, unexpected errors excluded, "
                 "as in `aggregate24.py`). Both count reports, not confirmed bugs. The window oracles ran "
                 "24 h per seed and the baselines 1 h, so only the first hour is compared.",
                 "Window oracle", "Baseline", rows, extra_cols=(("Engine", "engine"),))
    return rows


def main(argv):
    if len(argv) >= 2 and argv[0] == "ablation":
        ablation(argv[1])
    elif len(argv) >= 2 and argv[0] == "firsthour":
        firsthour(argv[1])
    elif len(argv) >= 3 and argv[0] == "all":
        ablation(argv[1])
        print()
        firsthour(argv[2])
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main(sys.argv[1:])
