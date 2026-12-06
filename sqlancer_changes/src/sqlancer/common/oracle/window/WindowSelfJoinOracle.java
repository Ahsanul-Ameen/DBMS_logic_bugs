package sqlancer.common.oracle.window;

import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.SQLGlobalState;
import sqlancer.common.oracle.window.WindowAdapter.Col;
import sqlancer.common.oracle.window.WindowAdapter.Table;

/**
 * Self-join reference (approach 5): the window rewritten as a correlated subquery (Baca, PVLDB 2024), which does not
 * use the window code. Slow, so small inputs only. Rule R12: the subquery reproduces the engine's ORDER BY, including
 * NULL placement, with NULL-safe partition and peer equality.
 */
public class WindowSelfJoinOracle<G extends SQLGlobalState<?, ?>> extends WindowOracleBase<G> {

    private static final String B = "wb";
    private static final String C = "wc";
    private static final int MAX_INPUT = 40;

    public WindowSelfJoinOracle(G state, WindowAdapter ad) {
        super(state, ad, "SELFJOIN");
    }

    private Table t;
    private String pred;
    private List<Col> partition;
    private Col orderCol;
    private boolean desc;

    private String as(String expr, String alias) {
        return expr.replace(t.name + ".", alias + ".");
    }

    /** x and y are in the same partition. */
    private String samePartition(String x, String y) {
        if (partition.isEmpty()) {
            return "1=1";
        }
        return partition.stream().map(c -> ad.nullSafeEq(x + "." + c.name, y + "." + c.name))
                .collect(Collectors.joining(" AND "));
    }

    /** Row x sorts strictly before row y by the ORDER BY column (rule R12). */
    private String before(String x, String y) {
        String a = x + "." + orderCol.name;
        String b = y + "." + orderCol.name;
        boolean nullsFirst = ad.nullsFirst(desc);
        String nulls = nullsFirst ? a + " IS NULL AND " + b + " IS NOT NULL" : a + " IS NOT NULL AND " + b + " IS NULL";
        return "(" + a + (desc ? " > " : " < ") + b + " OR (" + nulls + "))";
    }

    private String peer(String x, String y) {
        return ad.nullSafeEq(x + "." + orderCol.name, y + "." + orderCol.name);
    }

    /** Row x sorts strictly before row y by (ORDER BY column, row key). */
    private String beforeUnique(String x, String y) {
        StringBuilder keyBefore = new StringBuilder();
        StringBuilder prefix = new StringBuilder();
        for (String key : t.keys) {
            String kx = as(key, x);
            String ky = as(key, y);
            keyBefore.append(keyBefore.length() == 0 ? "" : " OR ").append("(").append(prefix).append(kx).append(" < ")
                    .append(ky).append(")");
            prefix.append(kx).append(" = ").append(ky).append(" AND ");
        }
        return "(" + before(x, y) + " OR (" + peer(x, y) + " AND (" + keyBefore + ")))";
    }

    /** Number of rows of y's partition that come before y in the unique order; z is a free alias. */
    private String position(String y, String z) {
        return "(SELECT COUNT(*) FROM " + t.name + " AS " + z + " WHERE (" + as(pred, z) + ") AND "
                + samePartition(z, y) + " AND " + beforeUnique(z, y) + ")";
    }

    private String sub(String select, String where) {
        return "(SELECT " + select + " FROM " + t.name + " AS " + B + " WHERE (" + as(pred, B) + ") AND "
                + samePartition(B, t.name) + (where.isEmpty() ? "" : " AND " + where) + ")";
    }

    @Override
    protected void doCheck() throws SQLException {
        t = ad.pickTable();
        WindowGen gen = new WindowGen(ad, t.cols);
        String v = ad.exactInt(t);
        pred = Randomly.fromOptions("1=1", gen.anyCol().ref() + " IS NOT NULL", v + " > 0", v + " % 2 = 0");
        partition = Randomly.getBoolean() ? gen.partitionCols() : Collections.emptyList();
        orderCol = gen.anyCol();
        desc = Randomly.getBoolean();

        Rows n = queryOrIgnore("SELECT COUNT(*) FROM " + t.name + " WHERE " + pred);
        if (n.rows.get(0).get(0).num > MAX_INPUT) {
            WindowStats.count(name + " | ignored (too many rows)");
            throw new IgnoreMeException();
        }

        String p = partition.isEmpty() ? ""
                : "PARTITION BY " + partition.stream().map(Col::ref).collect(Collectors.joining(", ")) + " ";
        String o = "ORDER BY " + orderCol.ref() + (desc ? " DESC" : "");
        String u = o + ", " + String.join(", ", t.keys);
        String vb = as(v, B);
        String here = position(t.name, C);
        String there = position(B, C);
        String agg = Randomly.fromOptions("SUM", "COUNT", "MIN", "MAX", "AVG");
        int lo = (int) Randomly.getNotCachedInteger(-3, 4);
        int hi = (int) Randomly.getNotCachedInteger(-3, 4);
        if (Integer.signum(lo) > Integer.signum(hi)) {
            // an empty frame such as "1 PRECEDING AND 3 PRECEDING" is legal and stays in the test
            int swap = lo;
            lo = hi;
            hi = swap;
        }

        List<String[]> cases = new ArrayList<>();
        cases.add(new String[] { "aggregate over the partition", agg + "(" + v + ") OVER (" + p + ")",
                sub(agg + "(" + vb + ")", "") });
        cases.add(new String[] { "COUNT(*) over the partition", "COUNT(*) OVER (" + p + ")", sub("COUNT(*)", "") });
        cases.add(new String[] { "RANK", "RANK() OVER (" + p + o + ")",
                "1 + " + sub("COUNT(*)", before(B, t.name)) });
        cases.add(new String[] { "DENSE_RANK", "DENSE_RANK() OVER (" + p + o + ")",
                "1 + COALESCE(" + sub("COUNT(DISTINCT " + B + "." + orderCol.name + ") + MAX(CASE WHEN " + B + "."
                        + orderCol.name + " IS NULL THEN 1 ELSE 0 END)", before(B, t.name)) + ", 0)" });
        cases.add(new String[] { "ROW_NUMBER", "ROW_NUMBER() OVER (" + p + u + ")", "1 + " + here });
        cases.add(new String[] { "running aggregate (default frame)", agg + "(" + v + ") OVER (" + p + o + ")",
                sub(agg + "(" + vb + ")", "(" + before(B, t.name) + " OR " + peer(B, t.name) + ")") });
        cases.add(new String[] { "aggregate over a ROWS frame",
                agg + "(" + v + ") OVER (" + p + u + " ROWS BETWEEN " + rows(lo) + " AND " + rows(hi) + ")",
                sub(agg + "(" + vb + ")", there + " - " + here + " BETWEEN " + lo + " AND " + hi) });
        cases.add(new String[] { "COUNT(*) over a ROWS frame",
                "COUNT(*) OVER (" + p + u + " ROWS BETWEEN " + rows(lo) + " AND " + rows(hi) + ")",
                sub("COUNT(*)", there + " - " + here + " BETWEEN " + lo + " AND " + hi) });
        cases.add(new String[] { "LAG", "LAG(" + v + ") OVER (" + p + u + ")",
                sub("MAX(" + vb + ")", there + " = " + here + " - 1") });
        cases.add(new String[] { "LEAD", "LEAD(" + v + ") OVER (" + p + u + ")",
                sub("MAX(" + vb + ")", there + " = " + here + " + 1") });
        cases.add(new String[] { "FIRST_VALUE", "FIRST_VALUE(" + v + ") OVER (" + p + u + ")",
                sub("MAX(" + vb + ")", there + " = 0") });

        String[] c = Randomly.fromList(cases);
        String keys = String.join(", ", t.keys);
        Rows[] r = queryBoth("SELECT " + keys + ", " + c[1] + " FROM " + t.name + " WHERE " + pred,
                "SELECT " + keys + ", " + c[2] + " FROM " + t.name + " WHERE " + pred, c[0]);
        WindowStats.count(name + " | checked: " + c[0]);
        WindowStats.count(name + " | rows " + WindowStats.bucket(r[0].rows.size()));
        if (!sameMultiset(r[0], r[1])) {
            mismatch(c[0], "window   : " + c[1] + " -> " + show(r[0]) + "\nself-join: " + show(r[1]));
        }
    }

    private static String rows(int offset) {
        return offset == 0 ? "CURRENT ROW" : offset < 0 ? -offset + " PRECEDING" : offset + " FOLLOWING";
    }
}
