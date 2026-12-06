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
import sqlancer.common.oracle.window.WindowAdapter.Col;
import sqlancer.common.oracle.window.WindowAdapter.Feature;
import sqlancer.common.oracle.window.WindowAdapter.Table;
import sqlancer.common.oracle.window.WindowGen.OrderTerm;

/**
 * Window equivalences (approach 2): Q' computes the same value with a different window. Arguments are bounded exact
 * integers (rule R9), and equivalences that depend on row order use a unique order (rule R4).
 */
public class WindowEquivalenceOracle<G extends SQLGlobalState<?, ?>> extends WindowOracleBase<G> {

    private static final class Equivalence {
        final String title;
        final String left;
        final String right;
        /** WINDOW clause appended to the query that computes the right side, or "". */
        final String windowClause;
        /** A further window computed in the same query, whose value is not compared; or null. */
        final String bystander;

        Equivalence(String title, String left, String right, String windowClause) {
            this(title, left, right, windowClause, null);
        }

        Equivalence(String title, String left, String right, String windowClause, String bystander) {
            this.title = title;
            this.left = left;
            this.right = right;
            this.windowClause = windowClause;
            this.bystander = bystander;
        }
    }

    public WindowEquivalenceOracle(G state, WindowAdapter ad) {
        super(state, ad, "EQUIV");
    }

    private List<Equivalence> equivalences(Table t, WindowGen gen) {
        String v = ad.exactInt(t);
        List<Col> pc = Randomly.getBoolean() ? gen.partitionCols() : Collections.emptyList();
        String pl = pc.stream().map(Col::ref).collect(Collectors.joining(", "));
        String p = pc.isEmpty() ? "" : "PARTITION BY " + pl + " ";
        List<OrderTerm> terms = gen.orderTerms(true);
        String o = terms.stream().map(OrderTerm::sql).collect(Collectors.joining(", "));
        String oExprs = terms.stream().map(x -> x.expr).collect(Collectors.joining(", "));
        String keys = String.join(", ", t.keys);
        String u = o + ", " + keys;
        String uRev = terms.stream().map(OrderTerm::reversed).collect(Collectors.joining(", ")) + ", "
                + t.keys.stream().map(k -> k + " DESC").collect(Collectors.joining(", "));
        String all = " ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING";
        String cond = gen.anyCol().ref() + " IS NOT NULL";
        String peers = pc.isEmpty() ? oExprs : pl + ", " + oExprs;
        Col a = gen.anyCol();

        List<Equivalence> e = new ArrayList<>();
        e.add(eq("AVG = SUM / COUNT", "AVG(" + v + ") OVER (" + p + ")",
                "SUM(" + v + ") OVER (" + p + ") * 1.0 / NULLIF(COUNT(" + v + ") OVER (" + p + "), 0)"));
        e.add(eq("partition SUM = SUM over the full ROWS frame", "SUM(" + v + ") OVER (" + p + ")",
                "SUM(" + v + ") OVER (" + p + "ORDER BY " + u + all + ")"));
        e.add(eq("COUNT(*) = SUM(1)", "COUNT(*) OVER (" + p + ")", "SUM(1) OVER (" + p + ")"));
        e.add(eq("MAX = -MIN(-v)", "MAX(" + v + ") OVER (" + p + "ORDER BY " + o + ")",
                "-MIN(-" + v + ") OVER (" + p + "ORDER BY " + o + ")"));
        e.add(eq("RANK = running COUNT - peers + 1", "RANK() OVER (" + p + "ORDER BY " + o + ")",
                "COUNT(*) OVER (" + p + "ORDER BY " + o + ") - COUNT(*) OVER (PARTITION BY " + peers + ") + 1"));
        e.add(eq("PERCENT_RANK = (RANK - 1) / (n - 1)", "PERCENT_RANK() OVER (" + p + "ORDER BY " + o + ")",
                "CASE WHEN COUNT(*) OVER (" + p + ") = 1 THEN 0.0 ELSE (RANK() OVER (" + p + "ORDER BY " + o
                        + ") - 1) * 1.0 / (COUNT(*) OVER (" + p + ") - 1) END"));
        e.add(eq("CUME_DIST = running COUNT / n", "CUME_DIST() OVER (" + p + "ORDER BY " + o + ")",
                "COUNT(*) OVER (" + p + "ORDER BY " + o + ") * 1.0 / COUNT(*) OVER (" + p + ")"));
        e.add(eq("ROW_NUMBER = running COUNT", "ROW_NUMBER() OVER (" + p + "ORDER BY " + u + ")",
                "COUNT(*) OVER (" + p + "ORDER BY " + u + " ROWS UNBOUNDED PRECEDING)"));
        e.add(eq("LAG = MAX over the previous row", "LAG(" + v + ") OVER (" + p + "ORDER BY " + u + ")",
                "MAX(" + v + ") OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING)"));
        e.add(eq("LEAD(v, 2) = MIN over the row 2 ahead", "LEAD(" + v + ", 2) OVER (" + p + "ORDER BY " + u + ")",
                "MIN(" + v + ") OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN 2 FOLLOWING AND 2 FOLLOWING)"));
        e.add(eq("FIRST_VALUE = LAST_VALUE in reverse order",
                "FIRST_VALUE(" + v + ") OVER (" + p + "ORDER BY " + u + ")",
                "LAST_VALUE(" + v + ") OVER (" + p + "ORDER BY " + uRev + all + ")"));
        e.add(eq("running SUM: RANGE = ROWS when the order is unique", "SUM(" + v + ") OVER (" + p + "ORDER BY " + u + ")",
                "SUM(" + v + ") OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)"));
        e.add(eq("3-row SUM = 2 preceding rows + current row",
                "SUM(" + v + ") OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)",
                "CASE WHEN COUNT(" + v + ") OVER (" + p + "ORDER BY " + u
                        + " ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) = 0 THEN NULL ELSE COALESCE(SUM(" + v + ") OVER ("
                        + p + "ORDER BY " + u + " ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING), 0) + COALESCE(" + v
                        + ", 0) END"));
        e.add(eq("single-row frame = the row's own value",
                "SUM(" + v + ") OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN CURRENT ROW AND CURRENT ROW)", v));
        e.add(eq("empty frame: COUNT = 0",
                "COUNT(*) OVER (" + p + "ORDER BY " + u + " ROWS BETWEEN 1 PRECEDING AND 3 PRECEDING)", "0"));
        e.add(eq("ROW_NUMBER forward + backward = n + 1", "ROW_NUMBER() OVER (" + p + "ORDER BY " + u + ")",
                "COUNT(*) OVER (" + p + ") + 1 - ROW_NUMBER() OVER (" + p + "ORDER BY " + uRev + ")"));
        e.add(eq("partition SUM = running SUM + SUM of the following rows", "SUM(" + v + ") OVER (" + p + ")",
                "CASE WHEN COUNT(" + v + ") OVER (" + p + ") = 0 THEN NULL ELSE COALESCE(SUM(" + v + ") OVER (" + p
                        + "ORDER BY " + u + " ROWS UNBOUNDED PRECEDING), 0) + COALESCE(SUM(" + v + ") OVER (" + p
                        + "ORDER BY " + u + " ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING), 0) END"));
        // a duplicated partition key must not change the partition (DuckDB #24629, fixed by PR #24685)
        e.add(eq("PARTITION BY a = PARTITION BY a, a", "SUM(" + v + ") OVER (PARTITION BY " + a.ref() + ")",
                "SUM(" + v + ") OVER (PARTITION BY " + a.ref() + ", " + a.ref() + ")"));
        // the same next to a window over (a, b), which must not be confused with (a, a)
        e.add(new Equivalence("PARTITION BY a = PARTITION BY a, a beside PARTITION BY a, b",
                "SUM(" + v + ") OVER (PARTITION BY " + a.ref() + ")",
                "SUM(" + v + ") OVER (PARTITION BY " + a.ref() + ", " + a.ref() + ")", "",
                "SUM(" + v + ") OVER (PARTITION BY " + a.ref() + ", " + gen.anyCol().ref() + ")"));
        if (ad.supports(Feature.NTH_VALUE)) {
            e.add(eq("NTH_VALUE(v, 1) = FIRST_VALUE", "NTH_VALUE(" + v + ", 1) OVER (" + p + "ORDER BY " + u + ")",
                    "FIRST_VALUE(" + v + ") OVER (" + p + "ORDER BY " + u + ")"));
        }
        if (ad.supports(Feature.FILTER)) {
            // a FILTER clause must not be ignored (DuckDB #2831)
            String fn = Randomly.fromOptions("SUM", "COUNT", "MIN", "MAX");
            e.add(eq("FILTER = CASE inside the aggregate", fn + "(" + v + ") FILTER (WHERE " + cond + ") OVER (" + p + ")",
                    fn + "(CASE WHEN " + cond + " THEN " + v + " END) OVER (" + p + ")"));
        }
        if (ad.supports(Feature.GROUPS_FRAME)) {
            e.add(eq("default frame = GROUPS up to the current group", "SUM(" + v + ") OVER (" + p + "ORDER BY " + o + ")",
                    "SUM(" + v + ") OVER (" + p + "ORDER BY " + o
                            + " GROUPS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)"));
        }
        if (ad.supports(Feature.NAMED_WINDOW)) {
            e.add(new Equivalence("inline window = named window", "SUM(" + v + ") OVER (" + p + "ORDER BY " + o + ")",
                    "SUM(" + v + ") OVER wn", " WINDOW wn AS (" + p + "ORDER BY " + o + ")"));
        }
        return e;
    }

    private static Equivalence eq(String title, String left, String right) {
        return new Equivalence(title, left, right, "");
    }

    @Override
    protected void doCheck() throws SQLException {
        Table t = ad.pickTable();
        WindowGen gen = new WindowGen(ad, t.cols);
        String pred = predicate(Collections.singletonList(t));
        Equivalence e = Randomly.fromList(equivalences(t, gen));
        String keys = String.join(", ", t.keys);
        String from = " FROM " + t.name + " WHERE " + pred;
        int k = t.keys.size();
        int rows;
        if (e.bystander != null) {
            // the right side shares its query with the bystander window
            Rows[] r = queryBoth("SELECT " + keys + ", " + e.left + from,
                    "SELECT " + keys + ", " + e.bystander + ", " + e.right + from, e.title);
            rows = r[0].rows.size();
            Rows right = new Rows();
            for (List<Cell> row : r[1].rows) {
                List<Cell> kept = new ArrayList<>(row);
                kept.remove(k);
                right.rows.add(kept);
            }
            if (!sameMultiset(r[0], right)) {
                mismatch(e.title, "left : " + e.left + " -> " + show(r[0]) + "\nright: " + e.right + " -> "
                        + show(right));
            }
        } else if (Randomly.getBoolean() && WindowStats.SIDE.isEmpty()) {
            // both windows in one query: the engine may evaluate them together (co-evaluation)
            Rows r;
            try {
                r = query("SELECT " + keys + ", " + e.left + ", " + e.right + from + e.windowClause);
            } catch (SQLException ex) {
                WindowStats.count(name + " | ignored (query error)");
                throw new IgnoreMeException();
            }
            rows = r.rows.size();
            for (List<Cell> row : r.rows) {
                if (!row.get(k).same(row.get(k + 1))) {
                    mismatch(e.title + " / one query", "left " + row.get(k) + ", right " + row.get(k + 1) + " in row "
                            + row.subList(0, k) + "\nleft : " + e.left + "\nright: " + e.right);
                }
            }
        } else {
            Rows[] r = queryBoth("SELECT " + keys + ", " + e.left + from,
                    "SELECT " + keys + ", " + e.right + from + e.windowClause, e.title);
            rows = r[0].rows.size();
            if (!sameMultiset(r[0], r[1])) {
                mismatch(e.title + " / two queries", "left : " + e.left + " -> " + show(r[0]) + "\nright: " + e.right
                        + " -> " + show(r[1]));
            }
        }
        WindowStats.count(name + " | rows " + WindowStats.bucket(rows));
        WindowStats.count(name + " | checked: " + e.title);
    }
}
