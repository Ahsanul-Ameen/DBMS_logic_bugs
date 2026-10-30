package sqlancer.common.oracle.window;

import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.SQLGlobalState;
import sqlancer.common.oracle.window.WindowAdapter.Cell;
import sqlancer.common.oracle.window.WindowAdapter.Designed;
import sqlancer.common.oracle.window.WindowAdapter.Feature;
import sqlancer.common.oracle.window.WindowAdapter.Table;
import sqlancer.common.oracle.window.WindowGen.Shape;
import sqlancer.common.oracle.window.WindowGen.Win;

/**
 * Fence oracle (approach 4): tests filter push-down below a window.
 *
 * <pre>
 * Q     : SELECT key, w FROM (SELECT key, T.*, W AS w FROM T WHERE pred) AS T WHERE filter
 * truth : CREATE TEMP TABLE fence AS SELECT key, W AS w FROM T WHERE pred;
 *         SELECT fence.key, fence.w FROM fence JOIN T ON T.key = fence.key WHERE filter
 * </pre>
 *
 * The filter runs after the window in both, so the results must be equal. Rule R11: the truth comes from a real
 * table, not a CTE (a filter can be pushed into a CTE too), and the filter reads the base table's columns.
 */
public class WindowFenceOracle<G extends SQLGlobalState<?, ?>> extends WindowOracleBase<G> {

    private static final String FENCE = "wfence";

    public WindowFenceOracle(G state, WindowAdapter ad) {
        super(state, ad, "FENCE");
    }

    @Override
    protected void doCheck() throws SQLException {
        // ---- the table: one that SQLancer generated, or the designed table with equal-but-different partition values
        boolean designed = Randomly.getNotCachedInteger(0, 3) == 0;
        Table t;
        String pred;
        Win w;
        if (designed) {
            Designed d = ad.designedTable();
            t = d.table;
            try {
                for (String sql : d.setup) {
                    execute(sql);
                }
            } catch (SQLException e) {
                WindowStats.count(name + " | ignored (error in setup query)");
                throw new IgnoreMeException();
            }
            pred = Randomly.fromOptions("1=1", t.name + ".v > 3", t.name + ".o <> 2");
            do {
                w = new WindowGen(ad, t.cols).generate();
            } while (w.shape == Shape.GLOBAL);
            w.partition = Collections.singletonList(t.cols.get(1));
        } else {
            t = ad.pickTable();
            pred = predicate(Collections.singletonList(t));
            w = new WindowGen(ad, t.cols).generate();
        }
        List<Table> tables = Collections.singletonList(t);
        String window = w.sql(t.keys);
        int k = t.keys.size();
        String keyList = selectList(t.keys, "wk");

        // ---- the filter applied after the window; {W} stands for the window value
        String kind;
        String filter;
        int choice = (int) Randomly.getNotCachedInteger(0, 10);
        if (!w.partition.isEmpty() && (choice < 5 || designed && choice < 8)) {
            kind = "value-distinguishing filter on the partition column";
            filter = Randomly.fromList(ad.distinguishingFilters(Randomly.fromList(w.partition)));
        } else if (choice < 8 && !designed) {
            kind = "random predicate on the table's columns";
            filter = ad.randomPredicate(tables);
        } else {
            kind = "filter on the window value";
            filter = "{W}" + Randomly.fromOptions(" IS NULL", " IS NOT NULL");
        }
        if (Randomly.getBooleanWithRatherLowProbability() && !kind.startsWith("filter on")) {
            filter = "(" + filter + ") AND {W} IS NOT NULL";
        }
        kind = (designed ? "designed table / " : "SQLancer table / ") + kind;

        String inner = "SELECT " + keyList + ", " + t.name + ".*, " + window + " AS w FROM " + t.name + " WHERE "
                + pred;
        String q = "SELECT " + names(t.name + ".", "wk", k) + ", " + t.name + ".w FROM (" + inner + ") AS " + t.name
                + " WHERE " + filter.replace("{W}", t.name + ".w");

        List<String> on = new ArrayList<>();
        for (int i = 0; i < k; i++) {
            on.add(ad.nullSafeEq(t.keys.get(i), FENCE + ".wk" + i));
        }
        String truth = "SELECT " + names(FENCE + ".", "wk", k) + ", " + FENCE + ".w FROM " + FENCE + " JOIN " + t.name
                + " ON " + String.join(" AND ", on) + " WHERE " + filter.replace("{W}", FENCE + ".w");

        Rows[] r;
        Rows cte = null;
        try {
            try {
                execute("DROP TABLE IF EXISTS " + FENCE);
                // saving the window result belongs to the Q' side; it is skipped when only Q is measured
                if (WindowStats.SIDE.isEmpty() || "QPRIME".equals(WindowStats.SIDE)) {
                    execute("CREATE TEMP TABLE " + FENCE + " AS SELECT " + keyList + ", " + window + " AS w FROM "
                            + t.name + " WHERE " + pred);
                }
            } catch (SQLException e) {
                WindowStats.count(name + " | ignored (error in setup query)");
                throw new IgnoreMeException();
            }
            r = queryBoth(q, truth, kind);
            if (ad.supports(Feature.MATERIALIZED_CTE) && Randomly.getBoolean()) {
                try {
                    cte = query("WITH " + t.name + " AS MATERIALIZED (" + inner + ") SELECT "
                            + names(t.name + ".", "wk", k) + ", " + t.name + ".w FROM " + t.name + " WHERE "
                            + filter.replace("{W}", t.name + ".w"));
                } catch (SQLException e) {
                    cte = null;
                }
            }
        } finally {
            try {
                execute("DROP TABLE IF EXISTS " + FENCE);
            } catch (SQLException e) {
                // the next check drops it again
            }
        }
        WindowStats.count(name + " | checked: " + kind);
        WindowStats.count(name + " | truth rows " + WindowStats.bucket(r[1].rows.size()));
        if (cte != null) {
            WindowStats.count(name + " | MATERIALIZED CTE " + (sameMultiset(cte, r[1]) ? "agrees with" : "DIFFERS from")
                    + " the real table");
        }
        if (!sameMultiset(r[0], r[1])) {
            Rows again = queryOrIgnore(q);
            String category = sameMultiset(r[0], again) ? kind : "Q is not deterministic";
            mismatch(category, "window: " + window + "\nfilter: " + filter + "\nQ     -> " + show(r[0]) + "\ntruth -> "
                    + show(r[1]) + diff(r[0], r[1]));
        }
    }

    /** Says whether Q returned wrong window values, or a different set of rows. */
    private static String diff(Rows q, Rows truth) {
        List<String> a = q.rows.stream().map(x -> x.subList(0, x.size() - 1).toString()).sorted()
                .collect(Collectors.toList());
        List<String> b = truth.rows.stream().map(x -> x.subList(0, x.size() - 1).toString()).sorted()
                .collect(Collectors.toList());
        if (a.equals(b)) {
            long wrong = 0;
            for (List<Cell> row : q.rows) {
                if (truth.rows.stream().noneMatch(x -> sameRow(x, row))) {
                    wrong++;
                }
            }
            return "\nsame rows, " + wrong + " wrong window value(s)";
        }
        return "\ndifferent set of rows";
    }
}
