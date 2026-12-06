import glob, os, subprocess
# Paths and ports can be overridden with environment variables.
TARGETS = {
    "master (20devel, dc168a83874)": (os.environ.get("PG_MASTER_PSQL", os.path.expanduser("~/pg-validation/builds/master/bin/psql")),
                                      os.environ.get("PG_MASTER_PORT", "5433")),
    "release 16.15 (7d3e000c596)":   (os.environ.get("PG_1615_PSQL", os.path.expanduser("~/pg-validation/builds/16.15/bin/psql")),
                                      os.environ.get("PG_1615_PORT", "5434")),
}
# The campaign's PostgreSQL fence logs in this repository (300 designed-table cases).
LOG_GLOB = os.environ.get("FENCE_LOG_GLOB", os.path.join(os.path.dirname(os.path.abspath(__file__)),
                          "..", "..", "runs24", "c24_postgres_WINDOW_FENCE_*.findings.log"))

def run_psql(psql_bin, port, sql):
    return subprocess.run(
        [psql_bin, "-h", "localhost", "-p", port, "-U", "postgres", "-X", "-q", "-A", "-t", "-F", "\t", "-v", "ON_ERROR_STOP=1"],
        input=sql, text=True, capture_output=True, check=True
    ).stdout

def load_designed_fence_cases():
    cases = []
    for path in sorted(glob.glob(LOG_GLOB)):
        with open(path, encoding="utf-8", errors="replace") as f:
            blocks = f.read().split("==== ")
        for b in blocks[1:]:
            lines = [ln.strip() for ln in b.splitlines() if ln.strip()]
            if "designed table" not in lines[0]:
                continue
            sql_lines = [ln for ln in lines if ln.startswith(("DROP ", "CREATE ", "INSERT ", "SELECT "))]
            selects = [i for i, ln in enumerate(sql_lines) if ln.startswith("SELECT ")]
            if len(selects) < 2:
                continue
            setup = sql_lines[:selects[0]]
            q_sql = sql_lines[selects[0]]
            t_sql = sql_lines[selects[1]]
            cases.append((lines[0], setup, q_sql, t_sql))
    return cases

def validate_fence(cases):
    print(f"=== 1. Replaying {len(cases)} self-contained WINDOW_FENCE (designed table) cases ===")
    script_parts = []
    for idx, (_, setup, q_sql, t_sql) in enumerate(cases):
        script_parts.extend(setup)
        script_parts.append(f"SELECT '@@CASE {idx}';")
        script_parts.append(q_sql)
        script_parts.append("SELECT '@@TRUTH';")
        script_parts.append(t_sql)
        script_parts.append("SELECT '@@END';")
        script_parts.append("DROP TABLE IF EXISTS wfence; DROP TABLE IF EXISTS wtwin;")
    full_sql = "\n".join(script_parts) + "\n"

    for label, (psql_bin, port) in TARGETS.items():
        out = run_psql(psql_bin, port, full_sql)
        mismatches = matches = 0
        state = None
        q_rows, t_rows = [], []
        for line in out.splitlines():
            if line.startswith("@@CASE "):
                state, q_rows, t_rows = "Q", [], []
            elif line == "@@TRUTH":
                state = "T"
            elif line == "@@END":
                if sorted(q_rows) == sorted(t_rows):
                    matches += 1
                else:
                    mismatches += 1
                state = None
            elif state == "Q":
                q_rows.append(line)
            elif state == "T":
                t_rows.append(line)
        print(f"  {label}: {mismatches} reproduced mismatches, {matches} matches (total {mismatches + matches})")

def explain_first_fence(cases):
    print("\n=== 2. EXPLAIN (VERBOSE, COSTS OFF) for WINDOW_FENCE case #1 ===")
    _, setup, q_sql, _ = cases[0]
    sql = "\n".join(setup) + f"\nEXPLAIN (VERBOSE, COSTS OFF) {q_sql}\n"
    for label, (psql_bin, port) in TARGETS.items():
        print(f"--- {label} ---")
        print(run_psql(psql_bin, port, sql).strip())

def validate_float_order():
    print("\n=== 3. Floating-point SUM order check (2,000 random tables each) ===")
    plsql = """
    SELECT setseed(0.42);
    DO $$
    DECLARE
      typ text;
      t int;
      nrows int;
      diff_groups int;
      diff_tables int;
      total_groups int;
      worst float8;
      g_cnt int;
      g_diff int;
      g_rel float8;
    BEGIN
      FOREACH typ IN ARRAY ARRAY['float4', 'float8'] LOOP
        diff_groups := 0; diff_tables := 0; total_groups := 0; worst := 0;
        FOR t IN 1..2000 LOOP
          EXECUTE 'DROP TABLE IF EXISTS f4test';
          EXECUTE format('CREATE TEMP TABLE f4test(id int, p boolean, x %s)', typ);
          nrows := 5 + floor(random() * 26)::int;
          EXECUTE format($q$
            INSERT INTO f4test
            SELECT i,
                   (ARRAY[true, false, NULL])[1 + floor(random()*3)::int],
                   (CASE floor(random()*3)::int
                      WHEN 0 THEN random()
                      WHEN 1 THEN (random()*6 - 3)
                      ELSE ((random()*2 - 1) * 2147483648.0)
                    END)::%s
            FROM generate_series(1, %s) AS i
          $q$, typ, nrows);
          WITH w AS (SELECT DISTINCT p, SUM(x) OVER (PARTITION BY p) AS ws FROM f4test),
               g AS (SELECT p, SUM(x) AS gs FROM f4test GROUP BY p)
          SELECT count(*),
                 count(*) FILTER (WHERE w.ws IS DISTINCT FROM g.gs),
                 COALESCE(max(abs(w.ws::float8 - g.gs::float8) / GREATEST(abs(w.ws::float8), abs(g.gs::float8)))
                          FILTER (WHERE w.ws IS DISTINCT FROM g.gs AND GREATEST(abs(w.ws::float8), abs(g.gs::float8)) > 0), 0)
          INTO g_cnt, g_diff, g_rel
          FROM w JOIN g ON w.p IS NOT DISTINCT FROM g.p;
          total_groups := total_groups + g_cnt;
          diff_groups := diff_groups + g_diff;
          IF g_diff > 0 THEN diff_tables := diff_tables + 1; END IF;
          IF g_rel > worst THEN worst := g_rel; END IF;
        END LOOP;
        RAISE NOTICE '%: 2000 tables, % partitions; window SUM != GROUP BY SUM in % partitions (% tables); worst rel diff = %',
          typ, total_groups, diff_groups, diff_tables, to_char(worst, '9.99EEEE');
      END LOOP;
    END $$;
    """
    for label, (psql_bin, port) in TARGETS.items():
        proc = subprocess.run(
            [psql_bin, "-h", "localhost", "-p", port, "-U", "postgres", "-X", "-q"],
            input=plsql, text=True, capture_output=True, check=True
        )
        print(f"--- {label} ---")
        for line in proc.stderr.splitlines():
            if "NOTICE:" in line:
                print(" ", line)

if __name__ == "__main__":
    cases = load_designed_fence_cases()
    validate_fence(cases)
    explain_first_fence(cases)
    validate_float_order()
