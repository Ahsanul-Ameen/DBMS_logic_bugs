"""Turns the gcov data of one measured run into the set of executed source lines (used by coverage.sh).

    python3 collect_lines.py sqlite   <dir with sqlite3.gcda>            <out.txt>
    python3 collect_lines.py postgres <dir with the .gcda tree of a run>  <out.txt>

The output has one "file:line" per executed line and a first line "# executable N" with the number of
executable lines in the files that were looked at.
  sqlite     file is the original source file of the amalgamation line (window.c, select.c, ...) and line is
             the line number in the amalgamation, as in the Windows measurement
  postgres   file is the path below the source root; only src/backend is kept
gcov is the one that belongs to the compiler of the coverage builds (the GCC on PATH), not /usr/bin/gcov.
"""
import gzip, json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

FTW = os.environ.get("FTW_ROOT") or os.path.join("/var/tmp", os.environ.get("USER", ""), "ftw")
ENGINES = os.path.join(FTW, "engines")
GCC = os.path.realpath(subprocess.check_output(["bash", "-c", "command -v gcc"]).decode().strip())
GCOV = os.path.join(os.path.dirname(GCC), "gcov")


def gcov_json(gcda):
    """-> list of {"file": ..., "lines": [...]} for one .gcda (its .gcno must be beside it)"""
    out = subprocess.run([GCOV, "--stdout", "--json-format", os.path.basename(gcda)], cwd=os.path.dirname(gcda),
                         stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout
    files = []
    for doc in out.decode("utf-8", "replace").splitlines():
        doc = doc.strip()
        if doc.startswith("{"):
            files += json.loads(doc).get("files", [])
    return files


def amalgamation_owner(path):
    """line number of the amalgamation -> original source file"""
    owner, cur = {}, "(amalgamation)"
    begin = re.compile(r"^/\*{6,} Begin file (\S+) \*")
    cont = re.compile(r"^/\*{6,} Continuing where we left off in (\S+) \*")
    with open(path, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f, 1):
            m = begin.match(line) or cont.match(line)
            if m:
                cur = m.group(1)
            owner[n] = cur
    return owner


def sqlite(d):
    cov = os.path.join(ENGINES, "sqlite-cov")
    link = os.path.join(d, "sqlite3.gcno")
    if not os.path.exists(link):
        os.symlink(os.path.join(cov, "sqlite3.gcno"), link)
    src = os.path.join(ENGINES, "src", "sqlite-jdbc-src", "work", "sqlite3.c")
    owner = amalgamation_owner(src)
    hit, executable = set(), 0
    for f in gcov_json(os.path.join(d, "sqlite3.gcda")):
        if os.path.basename(f["file"]) != "sqlite3.c":
            continue
        for l in f["lines"]:
            executable += 1
            if l["count"] > 0:
                hit.add("%s:%d" % (owner.get(l["line_number"], "?"), l["line_number"]))
    return hit, executable


def postgres(d):
    build = os.path.join(ENGINES, "src", "build-pg-cov")
    root = os.path.join(ENGINES, "src", "postgresql") + os.sep
    gcdas = []
    for base, _, names in os.walk(os.path.join(d, "src", "backend")):
        for n in names:
            if n.endswith(".gcda"):
                p = os.path.join(base, n)
                link = p[:-5] + ".gcno"
                if not os.path.lexists(link):
                    os.symlink(os.path.join(build, os.path.relpath(link, d)), link)
                gcdas.append(p)
    # a source line can be reported by several object files (static inline functions in headers are
    # not kept, only src/backend); executed if any of them executed it
    count = {}
    with ThreadPoolExecutor(8) as pool:
        for files in pool.map(gcov_json, gcdas):
            for f in files:
                path = os.path.normpath(os.path.join(build, f["file"]))
                if not path.startswith(root + "src/backend/"):
                    continue
                rel = path[len(root):]
                for l in f["lines"]:
                    k = "%s:%d" % (rel, l["line_number"])
                    count[k] = max(count.get(k, 0), l["count"])
    return {k for k, v in count.items() if v > 0}, len(count)


if __name__ == "__main__":
    engine, d, out = sys.argv[1:4]
    hit, executable = (sqlite if engine == "sqlite" else postgres)(d)
    with open(out, "w") as f:
        f.write("# executable %d\n" % executable)
        f.write("\n".join(sorted(hit)) + "\n")
    print("%-44s executed %6d of %d executable lines" % (os.path.basename(out), len(hit), executable))
