cd ~/ftw_cost/folding_the_window/linux; . ./env.sh
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 PATH=/usr/lib/jvm/java-21-openjdk-amd64/bin:$PATH
B=$ENGINES/src/build-pg-cov
./pg.sh start cov
find $B -name '*.gcda' -delete
for O in WINDOW_FOLD WINDOW_EQUIV WINDOW_PEER WINDOW_FENCE WINDOW_SELFJOIN; do
  ./run.sh --dbms postgres --oracle $O --checks 600 --seed 1 --queries 100 --seconds 3600 --port $PGPORT_COV --db-prefix cov --label pgcov_$O --quiet
  grep -E '\| compared$' $RUNS/pgcov_$O.stats.txt
done
./pg.sh stop cov
cd $B/src/backend/executor && gcov -f nodeWindowAgg.c -o . > ~/ftw_cost/gcov_summary.txt 2>&1
python3 - <<'P'
import re
L=open("nodeWindowAgg.c.gcov").read().splitlines()
ex=[l for l in L if re.match(r"\s*(#####|\d+\*?):",l)]
hit=[l for l in ex if not l.strip().startswith("#####")]
print("lines",len(hit),"/",len(ex))
P
grep -A3 "nodeWindowAgg.c'" ~/ftw_cost/gcov_summary.txt | head -4
cp nodeWindowAgg.c.gcov ~/ftw_cost/
echo DONE
