"""Investigation: are the PostgreSQL folding mismatches on float4 a false alarm of the oracle?

Claim to test: SUM over a float4 column can differ in its last digits between a window aggregate
(SUM(x) OVER (PARTITION BY p)) and a GROUP BY aggregate (the folding oracle's helper), because the two plans
add the same numbers in a different order and float4 addition rounds.

For many random tables: compare both sums per partition, for float4 and for float8, and record the largest
relative difference. The oracle's tolerance is 1e-9 (relative).

    python float4_sum_order.py [tables]
"""
import random, sys
import psycopg2

sys.path.insert(0, r"D:\Aaron\UTD\7. Fall 26\db_research\db_research_windows")
from pgconf import PG  # connection settings from PG* environment variables


def main(tables):
    con = psycopg2.connect(**PG)
    con.autocommit = True
    cur = con.cursor()
    cur.execute("SELECT version()")
    print(cur.fetchone()[0].split(",")[0])
    rng = random.Random(7)
    for typ in ("float4", "float8"):
        differing_tables = differing_groups = groups = 0
        worst = 0.0
        example = None
        for _ in range(tables):
            cur.execute("DROP TABLE IF EXISTS f4test")
            cur.execute(f"CREATE TABLE f4test(id int, p boolean, x {typ})")
            rows = []
            for i in range(rng.randint(5, 30)):
                p = rng.choice(["true", "false", "NULL"])
                # the magnitudes SQLancer produces: small fractions mixed with numbers around 1e9
                x = rng.choice([rng.uniform(0, 1), rng.uniform(-3, 3), float(rng.randint(-2 ** 31, 2 ** 31))])
                rows.append(f"({i}, {p}, {x!r})")
            cur.execute("INSERT INTO f4test VALUES " + ", ".join(rows))
            cur.execute("SELECT DISTINCT p, SUM(x) OVER (PARTITION BY p) FROM f4test")
            window = dict(cur.fetchall())
            cur.execute("SELECT p, SUM(x) FROM f4test GROUP BY p")
            grouped = dict(cur.fetchall())
            bad = False
            for k, w in window.items():
                g = grouped[k]
                groups += 1
                if w != g:
                    differing_groups += 1
                    bad = True
                    rel = abs(w - g) / max(abs(w), abs(g))
                    if rel > worst:
                        worst, example = rel, (w, g)
            differing_tables += bad
        print(f"{typ}: {tables} tables, {groups} partitions; window SUM != GROUP BY SUM in {differing_groups} "
              f"partitions ({differing_tables} tables); largest relative difference {worst:.2e}"
              + (f", e.g. {example[0]!r} vs {example[1]!r}" if example else ""))
    cur.execute("DROP TABLE IF EXISTS f4test")


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 2000)
