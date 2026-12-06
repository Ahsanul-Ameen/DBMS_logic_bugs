cd ~/ftw_cost/folding_the_window/linux; . ./env.sh
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 PATH=/usr/lib/jvm/java-21-openjdk-amd64/bin:$PATH
OUT=~/ftw_cost/cost.tsv; echo -e "oracle\tmode\tseconds\tcompared" > $OUT
for O in WINDOW_FOLD WINDOW_EQUIV WINDOW_PEER WINDOW_FENCE WINDOW_SELFJOIN; do
  for M in NONE Q FULL; do
    S=(); [ $M != FULL ] && S=(--side $M)
    t0=$(date +%s.%N)
    ./run.sh --dbms sqlite3 --bundled --oracle $O --checks 3000 --seed 1 --queries 100 --seconds 1800 "${S[@]}" --label cost_${O}_$M --quiet > /dev/null 2>&1
    t1=$(date +%s.%N)
    C=$(grep -E '\| compared$' $RUNS/cost_${O}_$M.stats.txt | awk '{print $1}')
    echo -e "$O\t$M\t$(echo "$t1 - $t0" | bc)\t$C" >> $OUT
  done
done
echo DONE >> $OUT
