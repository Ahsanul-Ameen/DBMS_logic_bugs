package sqlancer.common.oracle.window;

import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.UnaryOperator;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.SQLGlobalState;
import sqlancer.common.oracle.window.WindowAdapter.Cell;
import sqlancer.common.oracle.window.WindowAdapter.Col;
import sqlancer.common.oracle.window.WindowAdapter.Table;
import sqlancer.common.oracle.window.WindowGen.Shape;
import sqlancer.common.oracle.window.WindowGen.Win;

/**
 * Window folding (approach 1): CODDTest's constant folding applied to a window function.
 *
 * A helper query computes the window value, the folded query Q' substitutes it back as constants, and Q and Q' must
 * return the same rows.
 *
 * <pre>
 * Q  : SELECT key FROM (SELECT key, W AS w FROM T WHERE pred) s WHERE s.w op c
 * Q' : SELECT key FROM T WHERE (pred) AND ((CASE WHEN key IS k1 THEN v1 ... END) op c)
 * </pre>
 *
 * Soundness rules (G1_soundness_rules.md): R1 shared FROM/JOIN/WHERE, R2 NULL-safe matching, R3 exact literals,
 * R5 qualified row keys, R7 explicit binary collation, R8 error bounds for floating-point sums.
 */
public class WindowFoldOracle<G extends SQLGlobalState<?, ?>> extends WindowOracleBase<G> {

    /** Per table of this database: false if it holds a value that the engine does not send unchanged (rule R3). */
    private final Map<String, Boolean> sendable = new HashMap<>();

    public WindowFoldOracle(G state, WindowAdapter ad) {
        super(state, ad, "FOLD");
    }

    @Override
    protected void doCheck() throws SQLException {
        // ---- FROM, JOIN, WHERE shared by Q, the helper and Q' (rule R1)
        List<Table> tables = new ArrayList<>();
        tables.add(ad.pickTable());
        String from = tables.get(0).name;
        if (Randomly.getBooleanWithRatherLowProbability()) {
            Table second = ad.pickTable();
            if (!second.name.equals(from)) {
                tables.add(second);
                String join = Randomly.fromOptions("INNER JOIN", "LEFT JOIN", "CROSS JOIN");
                from += " " + join + " " + second.name;
                if (!"CROSS JOIN".equals(join)) {
                    from += " ON " + ad.randomPredicate(tables);
                }
            }
        }
        for (Table t : tables) {
            requireSendable(t);
        }
        List<String> keys = tables.stream().flatMap(t -> t.keys.stream()).collect(Collectors.toList());
        String pred = predicate(tables);
        Win w = new WindowGen(ad, WindowAdapter.allColumns(tables)).generate();
        String window = w.sql(keys);

        // ---- helper query and folded expression
        boolean partitionLiteralSafe = w.partition.stream().allMatch(c -> WindowGen.literalSafe(ad, c));
        boolean groupFold = w.aggregate && partitionLiteralSafe && !Randomly.getBooleanWithRatherLowProbability();
        String helperPred = WindowStats.broken("R1") ? "1=1" : pred;
        String fold;
        List<Cell> values;
        String how;
        // rule R8: error bounds of floating-point sums, by value; null if the comparison needs none
        Map<Double, Double> bounds = null;
        if (groupFold && w.shape == Shape.GLOBAL) {
            // the helper is a plain aggregate: it does not run the window code at all
            how = "aggregate helper";
            Rows h = exactLiterals(queryOrIgnore("SELECT " + w.call + " FROM " + from + " WHERE " + helperPred));
            values = h.column(0);
            // safe: an aggregate with no GROUP BY always returns exactly one row, even over no rows
            // (0 for COUNT, NULL for SUM/AVG/MIN/MAX)
            fold = values.get(0).lit;
            bounds = floatBounds(w, h, 0, from, helperPred, null);
        } else if (groupFold) {
            how = "GROUP BY helper";
            String p = w.partition.stream().map(Col::ref).collect(Collectors.joining(", "));
            Rows h = exactLiterals(queryOrIgnore(
                    "SELECT " + p + ", " + w.call + " FROM " + from + " WHERE " + helperPred + " GROUP BY " + p));
            values = h.column(w.partition.size());
            List<String> refs = w.partition.stream().map(Col::ref).collect(Collectors.toList());
            fold = caseOf(h, refs);
            bounds = floatBounds(w, h, w.partition.size(), from, helperPred, p);
        } else {
            how = "row-key helper";
            Rows h = exactLiterals(queryOrIgnore(
                    "SELECT " + String.join(", ", keys) + ", " + window + " FROM " + from + " WHERE " + helperPred));
            values = h.column(keys.size());
            fold = caseOf(h, keys);
        }
        if (values.size() > MAX_ROWS) {
            WindowStats.count(name + " | ignored (too many rows)");
            throw new IgnoreMeException();
        }
        WindowStats.count(name + " | helper rows " + WindowStats.bucket(values.size()));

        // ---- Q and Q'
        String inner = "SELECT " + selectList(keys, "wk") + ", " + window + " AS w FROM " + from + " WHERE " + pred;
        boolean cte = Randomly.getBooleanWithRatherLowProbability();
        String head = cte ? "WITH s AS (" + inner + ") " : "";
        String source = cte ? "s" : "(" + inner + ") AS s";
        String q;
        String qf;
        String form;
        if (Randomly.getBoolean()) {
            form = "filter";
            UnaryOperator<String> cmp = comparison(values);
            q = head + "SELECT " + names("s.", "wk", keys.size()) + " FROM " + source + " WHERE " + cmp.apply("s.w");
            qf = "SELECT " + String.join(", ", keys) + " FROM " + from + " WHERE (" + pred + ") AND ("
                    + cmp.apply(fold) + ")";
        } else {
            form = "projection";
            q = head + "SELECT " + names("s.", "wk", keys.size()) + ", s.w FROM " + source;
            qf = "SELECT " + String.join(", ", keys) + ", " + fold + " FROM " + from + " WHERE " + pred;
        }
        String what = w.shape + " / " + how + " / " + form;
        Rows[] r = queryBoth(q, qf, what);
        WindowStats.count(name + " | checked " + how);
        // the R8 bounds apply only to the projection form: the filter form returns just the key columns,
        // which are exact, and comparison() already turned any inexact value into IS NULL / IS NOT NULL
        boolean same = bounds != null && "projection".equals(form) ? sameMultiset(r[0], r[1], bounds)
                : sameMultiset(r[0], r[1]);
        if (!same) {
            Rows again = queryOrIgnore(q);
            String category = sameMultiset(r[0], again) ? what : "Q is not deterministic";
            mismatch(category, "window: " + window + "\nQ  -> " + show(r[0]) + "\nQ' -> " + show(r[1]));
        }
    }

    /**
     * Rule R3: a table holding a value that the engine does not send to the client unchanged is not folded (its
     * literal would be another value). Checked once per database.
     */
    private void requireSendable(Table t) {
        Boolean ok = sendable.get(t.name);
        if (ok == null) {
            String lossy = t.cols.stream().map(ad::notSentUnchanged).filter(Objects::nonNull)
                    .collect(Collectors.joining(" OR "));
            ok = true;
            if (!lossy.isEmpty() && !WindowStats.broken("R3")) {
                try {
                    ok = query("SELECT 1 FROM " + t.name + " WHERE " + lossy + " LIMIT 1").rows.isEmpty();
                } catch (SQLException e) {
                    ok = true; // the question could not be asked: fold as before
                }
            }
            sendable.put(t.name, ok);
        }
        if (!ok) {
            WindowStats.count(name + " | ignored (table holds text that the engine does not send unchanged)");
            throw new IgnoreMeException();
        }
    }

    /**
     * Rule R8: a helper with another plan adds floating-point values in another order. Two correct sums of n values
     * differ by at most 2 * n * u * sum(|x|) (u = 2^-24 single, 2^-53 double precision; divided by n for AVG).
     *
     * @return the bound for every numeric helper value, or null if the helper has no inexact SUM or AVG
     */
    private Map<Double, Double> floatBounds(Win w, Rows helper, int keyCols, String from, String pred,
            String groupBy) {
        boolean avg = "AVG".equals(w.fn);
        if (!"SUM".equals(w.fn) && !avg || WindowStats.broken("R8")
                || helper.column(keyCols).stream().noneMatch(Cell::isInexact)) {
            return null;
        }
        Map<String, double[]> counts = new HashMap<>();
        try {
            Rows b = query("SELECT " + (groupBy == null ? "" : groupBy + ", ") + "COUNT(" + w.arg + ")" + w.filter
                    + ", SUM(ABS(" + w.arg + "))" + w.filter + " FROM " + from + " WHERE " + pred
                    + (groupBy == null ? "" : " GROUP BY " + groupBy));
            for (List<Cell> row : b.rows) {
                Cell n = row.get(keyCols);
                Cell s = row.get(keyCols + 1);
                if (n.cls == Cell.NUMERIC && s.cls == Cell.NUMERIC) {
                    counts.put(keyOf(row, keyCols), new double[] { n.num, s.num });
                }
            }
        } catch (SQLException e) {
            counts.clear();
        }
        Map<Double, Double> bounds = new HashMap<>();
        boolean unbounded = false;
        for (List<Cell> row : helper.rows) {
            Cell v = row.get(keyCols);
            if (v.cls != Cell.NUMERIC) {
                continue;
            }
            double bound = Double.POSITIVE_INFINITY;
            double[] ns = counts.get(keyOf(row, keyCols));
            if (ns != null) {
                double nu = ns[0] * (v.single ? 0x1p-24 : 0x1p-53);
                // the sum of absolute values is itself rounded, by at most a factor 1 + n * u
                bound = 2 * nu * ns[1] * (1 + 2 * nu) / (avg && ns[0] > 0 ? ns[0] : 1);
                if (Double.isNaN(bound)) {
                    bound = Double.POSITIVE_INFINITY;
                }
            }
            unbounded |= bound == Double.POSITIVE_INFINITY;
            bounds.merge(v.num, bound, Math::max);
        }
        WindowStats.count(name + (unbounded ? " | float sum compared for NULL-ness only (no error bound)"
                : " | float sum compared within its error bound"));
        return bounds;
    }

    private static String keyOf(List<Cell> row, int keyCols) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < keyCols; i++) {
            sb.append(row.get(i)).append('\u0001');
        }
        return sb.toString();
    }

    /** Rule R3: if a helper value has no exact literal, Q' would be another query, so no comparison is made. */
    private Rows exactLiterals(Rows helper) {
        for (List<Cell> row : helper.rows) {
            for (Cell c : row) {
                if (!c.exactLiteral) {
                    WindowStats.count(name + " | ignored (value has no exact literal)");
                    throw new IgnoreMeException();
                }
            }
        }
        return helper;
    }

    /** CASE WHEN ref1 IS v1 AND ref2 IS v2 THEN value ... END; the last column of the helper is the value. */
    private String caseOf(Rows helper, List<String> refs) {
        if (helper.rows.isEmpty()) {
            return "NULL";
        }
        StringBuilder sb = new StringBuilder("(CASE");
        for (List<Cell> row : helper.rows) {
            sb.append(" WHEN ");
            for (int i = 0; i < refs.size(); i++) {
                // rule R2: NULL-safe, and the column on the left so that its collation and affinity apply
                sb.append(i == 0 ? "" : " AND ").append(WindowStats.broken("R2") ? refs.get(i) + " = " + row.get(i).lit
                        : ad.nullSafeEq(refs.get(i), row.get(i).lit));
            }
            sb.append(" THEN ").append(row.get(refs.size()).lit);
        }
        return sb.append(" END)").toString();
    }

    /** A comparison of the window value with a constant from the helper's values (s.w in Q, the fold in Q'). */
    private UnaryOperator<String> comparison(List<Cell> values) {
        List<Cell> exact = values.stream().filter(c -> !c.isNull() && !c.isInexact()).collect(Collectors.toList());
        boolean anyInexact = values.stream().anyMatch(Cell::isInexact);
        // rule R8: floating-point values are only tested for NULL-ness here
        if (exact.isEmpty() || anyInexact || Randomly.getBooleanWithRatherLowProbability()) {
            String test = Randomly.fromOptions(" IS NULL", " IS NOT NULL");
            return e -> e + test;
        }
        Cell c = Randomly.fromList(exact);
        // rule R7: the same explicit collation on both sides, whatever collation the window value carried
        UnaryOperator<String> left = e -> c.text && !WindowStats.broken("R7") ? ad.binaryCollate(e) : e;
        if (Randomly.getBooleanWithRatherLowProbability()) {
            return e -> ad.nullSafeEq(left.apply(e), c.lit);
        }
        String op = Randomly.fromOptions("=", "<>", "<", "<=", ">", ">=");
        return e -> left.apply(e) + " " + op + " " + c.lit;
    }
}
