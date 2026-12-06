import os, re, sys

RESULTS_DIR = os.environ.get("RESULTS_DIR", os.path.expanduser("~/duckdb-cov/results"))
STATS_DIR = os.environ.get("STATS_DIR", os.path.join("/var/tmp", os.environ.get("USER", ""), "ftw", "runs"))

TARGETS = [
    ("WINDOW_FOLD", "Window Fold (`WINDOW_FOLD`)"),
    ("WINDOW_EQUIV", "Window Equiv (`WINDOW_EQUIV`)"),
    ("WINDOW_PEER", "Window Peer (`WINDOW_PEER`)"),
    ("WINDOW_FENCE", "Window Fence (`WINDOW_FENCE`)"),
    ("WINDOW_SELFJOIN", "Window SelfJoin (`WINDOW_SELFJOIN`)"),
    ("WINDOW_ALL5", "**Combined 5 Window Oracles**"),
    ("QUERY_PARTITIONING", "TLP (`QUERY_PARTITIONING`)"),
    ("NOREC", "NoREC (`NOREC`)"),
]

def parse_lcov(path):
    """Return dict: filepath -> (lh, lf, fnh, fnf)."""
    files = {}
    if not os.path.exists(path):
        return files
    cur = None
    lh = lf = fnh = fnf = 0
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("SF:"):
                cur = line[3:].strip()
                lh = lf = fnh = fnf = 0
            elif line.startswith("LH:"):
                lh = int(line[3:].strip())
            elif line.startswith("LF:"):
                lf = int(line[3:].strip())
            elif line.startswith("FNH:"):
                fnh = int(line[4:].strip())
            elif line.startswith("FNF:"):
                fnf = int(line[4:].strip())
            elif line.startswith("end_of_record") and cur:
                files[cur] = (lh, lf, fnh, fnf)
                cur = None
    return files

def agg(files, pred):
    lh = lf = fnh = fnf = 0
    for p, (a, b, c, d) in files.items():
        if pred(p):
            lh += a; lf += b; fnh += c; fnf += d
    lp = (100.0 * lh / lf) if lf else 0.0
    fp = (100.0 * fnh / fnf) if fnf else 0.0
    return lh, lf, lp, fnh, fnf, fp

def get_compared(key):
    if key == "WINDOW_ALL5":
        total = 0
        for o in ("WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"):
            v = get_compared(o)
            if v.isdigit():
                total += int(v)
        return str(total)
    st = os.path.join(STATS_DIR, f"cov_duckdb_{key}.stats.txt")
    if os.path.exists(st):
        txt = open(st, encoding="utf-8", errors="replace").read()
        m = re.search(r"(\d+)\s+duckdb\s+\w+\s+\|\s+compared", txt)
        if m:
            return m.group(1)
    return "—"

def fmt(lh, lf, lp):
    return f"{lh}/{lf} ({lp:.1f}%)"

print("\n## DuckDB v2.1.0-alpha58374 Window Coverage Summary\n")
print("| Oracle / Baseline | Comparisons | Overall DuckDB Lines | `physical_window.cpp` Lines | `physical_window.cpp` Funcs | Window Exec Core Lines | All 56 Window Files Lines |")
print("| :--- | :---: | :---: | :---: | :---: | :---: | :---: |")

for key, label in TARGETS:
    full_info = os.path.join(RESULTS_DIR, f"full_{key}.info")
    win_info = os.path.join(RESULTS_DIR, f"window_{key}.info")
    full_files = parse_lcov(full_info)
    win_files = parse_lcov(win_info)
    if not win_files:
        continue

    ov_lh, ov_lf, ov_lp, *_ = agg(full_files, lambda p: "/src/duckdb/" in p)
    pw_lh, pw_lf, pw_lp, pw_fh, pw_ff, pw_fp = agg(win_files, lambda p: p.endswith("/physical_window.cpp"))
    core_lh, core_lf, core_lp, *_ = agg(
        win_files,
        lambda p: p.endswith("/physical_window.cpp")
        or p.endswith("/physical_streaming_window.cpp")
        or ("/src/function/window/" in p and p.endswith(".cpp")),
    )
    all_lh, all_lf, all_lp, *_ = agg(win_files, lambda p: True)

    print(
        f"| {label} | {get_compared(key)} | {fmt(ov_lh, ov_lf, ov_lp)} "
        f"| **{fmt(pw_lh, pw_lf, pw_lp)}** | **{fmt(pw_fh, pw_ff, pw_fp)}** "
        f"| {fmt(core_lh, core_lf, core_lp)} | {fmt(all_lh, all_lf, all_lp)} |"
    )
