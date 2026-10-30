package sqlancer.common.oracle.window;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.common.oracle.window.WindowAdapter.Col;
import sqlancer.common.oracle.window.WindowAdapter.Feature;
import sqlancer.common.oracle.window.WindowAdapter.Kind;

/**
 * Generates random window function calls whose value is deterministic for every row. Rule R4: a function that depends
 * on the order of tied rows (ROW_NUMBER, LAG, any ROWS frame, ...) gets the row key appended to its ORDER BY; one that
 * gives tied rows the same value (RANK, aggregates over RANGE or GROUPS) does not, so ties stay in the test.
 */
public final class WindowGen {

    public enum Shape {
        /** aggregate OVER () */
        GLOBAL,
        /** aggregate OVER (PARTITION BY ...) */
        PARTITION,
        /** anything with ORDER BY */
        ORDERED
    }

    public static final class OrderTerm {
        public final String expr;
        public final boolean desc;
        public final String nulls;

        OrderTerm(String expr, boolean desc, String nulls) {
            this.expr = expr;
            this.desc = desc;
            this.nulls = nulls;
        }

        public String sql() {
            return expr + (desc ? " DESC" : "") + nulls;
        }

        /** The exact opposite order; only defined for a term with an explicit NULLS FIRST / NULLS LAST. */
        public String reversed() {
            return expr + (desc ? "" : " DESC") + (" NULLS FIRST".equals(nulls) ? " NULLS LAST" : " NULLS FIRST");
        }
    }

    public static final class Win {
        public Shape shape;
        /** The call before OVER, for example "SUM(t0.c1) FILTER (WHERE ...)". */
        public String call;
        /** True if the call is a plain aggregate, so GROUP BY can compute the same value without a window. */
        public boolean aggregate;
        /** For an aggregate call: its function ("SUM"), its argument and its FILTER clause ("" if none). */
        public String fn = "";
        public String arg = "";
        public String filter = "";
        public List<Col> partition = new ArrayList<>();
        public List<OrderTerm> order = new ArrayList<>();
        public String frame = "";
        /** True if the row key must be appended to ORDER BY (rule R4). */
        public boolean unique;

        public String partitionSql() {
            return partition.isEmpty() ? ""
                    : "PARTITION BY " + partition.stream().map(Col::ref).collect(Collectors.joining(", "));
        }

        public String orderSql(List<String> keys, boolean tiebreak) {
            List<String> terms = order.stream().map(OrderTerm::sql).collect(Collectors.toList());
            if (tiebreak) {
                terms.addAll(keys);
            }
            return terms.isEmpty() ? "" : "ORDER BY " + String.join(", ", terms);
        }

        public String sql(List<String> keys) {
            return sql(keys, unique);
        }

        public String sql(List<String> keys, boolean tiebreak) {
            String over = String.join(" ", Arrays.asList(partitionSql(), orderSql(keys, tiebreak), frame)).trim()
                    .replaceAll(" +", " ");
            return call + " OVER (" + over + ")";
        }
    }

    private final WindowAdapter ad;
    private final List<Col> cols;
    /** Parts of the last call made by {@link #aggregateCall()}. */
    private String lastFn = "";
    private String lastArg = "";
    private String lastFilter = "";

    public WindowGen(WindowAdapter ad, List<Col> cols) {
        this.ad = ad;
        this.cols = cols;
        if (cols.isEmpty()) {
            throw new IgnoreMeException();
        }
    }

    public Col anyCol() {
        return Randomly.fromList(cols);
    }

    public Col colOf(Kind... kinds) {
        List<Kind> wanted = Arrays.asList(kinds);
        List<Col> ok = ad.looselyTyped() ? cols
                : cols.stream().filter(c -> wanted.contains(c.kind)).collect(Collectors.toList());
        return ok.isEmpty() ? null : Randomly.fromList(ok);
    }

    /** Columns whose values survive being written as a literal (rule R3). */
    public static boolean literalSafe(WindowAdapter ad, Col c) {
        return ad.looselyTyped() || c.kind != Kind.OTHER;
    }

    public List<Col> partitionCols() {
        List<Col> p = new ArrayList<>();
        int n = Randomly.getBooleanWithRatherLowProbability() ? 2 : 1;
        for (int i = 0; i < n; i++) {
            Col c = anyCol();
            if (!p.contains(c)) {
                p.add(c);
            }
        }
        return p;
    }

    /**
     * @param explicitNulls
     *            always write NULLS FIRST / NULLS LAST, so that the order can be reversed exactly in every dialect
     */
    public List<OrderTerm> orderTerms(boolean explicitNulls) {
        List<OrderTerm> terms = new ArrayList<>();
        int n = Randomly.getBooleanWithRatherLowProbability() ? 2 : 1;
        for (int i = 0; i < n; i++) {
            String nulls = "";
            if (ad.supports(Feature.NULLS_ORDER) && (explicitNulls || Randomly.getBooleanWithRatherLowProbability())) {
                nulls = Randomly.fromOptions(" NULLS FIRST", " NULLS LAST");
            }
            terms.add(new OrderTerm(anyCol().ref(), Randomly.getBoolean(), nulls));
        }
        return terms;
    }

    /** A plain aggregate call, or null if no column has a usable type. */
    public String aggregateCall() {
        String fn = Randomly.fromOptions("COUNT(*)", "COUNT", "SUM", "AVG", "MIN", "MAX");
        String call;
        lastFn = fn;
        lastArg = "";
        lastFilter = "";
        if ("COUNT(*)".equals(fn)) {
            call = fn;
        } else if ("COUNT".equals(fn)) {
            call = "COUNT(" + anyCol().ref() + ")";
        } else if ("SUM".equals(fn) || "AVG".equals(fn)) {
            Col c = colOf(Kind.INT, Kind.EXACT, Kind.FLOAT);
            if (c == null) {
                return null;
            }
            call = fn + "(" + c.ref() + ")";
            lastArg = c.ref();
        } else {
            Col c = colOf(Kind.INT, Kind.EXACT, Kind.FLOAT, Kind.TEXT);
            if (c == null) {
                return null;
            }
            // rule R6: MIN/MAX over texts that a collation treats as equal ('a', 'A') could return either one
            boolean collate = ad.looselyTyped() || c.kind == Kind.TEXT;
            call = fn + "(" + (collate ? ad.binaryCollate(c.ref()) : c.ref()) + ")";
        }
        if (ad.supports(Feature.FILTER) && Randomly.getBooleanWithRatherLowProbability()) {
            lastFilter = " FILTER (WHERE " + anyCol().ref() + " IS NOT NULL)";
            call += lastFilter;
        }
        return call;
    }

    private String valueArg() {
        Col c = colOf(Kind.INT, Kind.EXACT, Kind.FLOAT, Kind.TEXT, Kind.BOOL);
        return c == null ? null : c.ref();
    }

    private static String bound(int index, int n) {
        switch (index) {
        case 0:
            return "UNBOUNDED PRECEDING";
        case 1:
            return n + " PRECEDING";
        case 2:
            return "CURRENT ROW";
        case 3:
            return n + " FOLLOWING";
        default:
            return "UNBOUNDED FOLLOWING";
        }
    }

    /** "BETWEEN a AND b" with a not after b; "2 PRECEDING AND 5 PRECEDING" (an empty frame) can occur on purpose. */
    private static String frameBounds() {
        int start = (int) Randomly.getNotCachedInteger(0, 4);
        int end = (int) Randomly.getNotCachedInteger(Math.max(start, 1), 5);
        return "BETWEEN " + bound(start, (int) Randomly.getNotCachedInteger(0, 4)) + " AND "
                + bound(end, (int) Randomly.getNotCachedInteger(0, 4));
    }

    private String exclude() {
        if (ad.supports(Feature.EXCLUDE) && Randomly.getBooleanWithRatherLowProbability()) {
            return Randomly.fromOptions(" EXCLUDE CURRENT ROW", " EXCLUDE GROUP", " EXCLUDE TIES",
                    " EXCLUDE NO OTHERS");
        }
        return "";
    }

    public Win generate() {
        Win w = new Win();
        int r = (int) Randomly.getNotCachedInteger(0, 100);
        w.shape = r < 15 ? Shape.GLOBAL : r < 45 ? Shape.PARTITION : Shape.ORDERED;
        if (w.shape != Shape.GLOBAL && (w.shape == Shape.PARTITION || Randomly.getBoolean())) {
            w.partition = partitionCols();
        }
        if (w.shape != Shape.ORDERED) {
            w.call = aggregateCall();
            w.aggregate = true;
            if (w.call == null) {
                throw new IgnoreMeException();
            }
            w.fn = lastFn;
            w.arg = lastArg;
            w.filter = lastFilter;
            return w;
        }
        w.order = orderTerms(false);
        int kind = (int) Randomly.getNotCachedInteger(0, 100);
        if (kind < 20) {
            // every tied row gets the same value: no tiebreaker (rule R4)
            w.call = Randomly.fromOptions("RANK()", "DENSE_RANK()", "PERCENT_RANK()", "CUME_DIST()");
        } else if (kind < 50) {
            w.unique = true;
            String arg = valueArg();
            List<String> calls = new ArrayList<>(
                    Arrays.asList("ROW_NUMBER()", "NTILE(" + Randomly.getNotCachedInteger(1, 5) + ")"));
            if (arg != null) {
                calls.add("LAG(" + arg + ")");
                calls.add("LEAD(" + arg + ")");
                calls.add("LAG(" + arg + ", " + Randomly.getNotCachedInteger(0, 4) + ")");
                calls.add("LEAD(" + arg + ", " + Randomly.getNotCachedInteger(0, 4) + ")");
                calls.add("FIRST_VALUE(" + arg + ")");
                calls.add("LAST_VALUE(" + arg + ")");
                if (ad.supports(Feature.NTH_VALUE)) {
                    calls.add("NTH_VALUE(" + arg + ", " + Randomly.getNotCachedInteger(1, 4) + ")");
                }
            }
            w.call = Randomly.fromList(calls);
            if (w.call.startsWith("FIRST") || w.call.startsWith("LAST") || w.call.startsWith("NTH")) {
                if (Randomly.getBoolean()) {
                    w.frame = "ROWS " + frameBounds() + exclude();
                }
            }
        } else {
            w.call = aggregateCall();
            if (w.call == null) {
                throw new IgnoreMeException();
            }
            int f = (int) Randomly.getNotCachedInteger(0, 100);
            if (f < 40) {
                w.frame = ""; // default frame: RANGE UNBOUNDED PRECEDING, tie-stable
            } else if (f < 75) {
                w.frame = "ROWS " + frameBounds() + exclude();
                w.unique = true;
            } else if (f < 90 && ad.supports(Feature.GROUPS_FRAME)) {
                w.frame = "GROUPS " + frameBounds() + exclude();
            } else {
                // RANGE with an offset allows one ORDER BY column, so no tiebreaker: aggregates only
                Col o = colOf(Kind.INT);
                if (o != null) {
                    w.order = new ArrayList<>(Arrays.asList(new OrderTerm(o.ref(), Randomly.getBoolean(), "")));
                    w.frame = "RANGE " + frameBounds() + exclude();
                }
            }
        }
        return w;
    }
}
