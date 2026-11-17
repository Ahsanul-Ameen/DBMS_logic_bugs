package sqlancer.common.oracle.window;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.SQLGlobalState;
import sqlancer.common.oracle.TestOracle;
import sqlancer.common.oracle.window.WindowAdapter.Cell;
import sqlancer.common.oracle.window.WindowAdapter.Table;
import sqlancer.common.query.ExpectedErrors;

/**
 * Shared machinery of the window oracles: running the string-built queries, comparing results as multisets (with a
 * tolerance for inexact numbers) and recording findings.
 */
public abstract class WindowOracleBase<G extends SQLGlobalState<?, ?>> implements TestOracle<G> {

    protected static final int MAX_ROWS = 150;

    protected final G state;
    protected final WindowAdapter ad;
    protected final ExpectedErrors errors = new ExpectedErrors();
    protected final String name;
    /** The statements of the current check, in execution order. */
    protected final List<String> trace = new ArrayList<>();
    private String lastQuery = "";

    protected WindowOracleBase(G state, WindowAdapter ad, String name) {
        this.state = state;
        this.ad = ad;
        this.name = ad.dbms() + " " + name;
        ad.addExpectedErrors(errors);
    }

    @Override
    public final void check() throws SQLException {
        trace.clear();
        WindowStats.count(name + " | attempted");
        doCheck();
        WindowStats.compared(name);
    }

    protected abstract void doCheck() throws SQLException;

    @Override
    public String getLastQueryString() {
        return lastQuery;
    }

    // ---------------------------------------------------------------- queries

    protected static final class Rows {
        public final List<List<Cell>> rows = new ArrayList<>();

        public List<Cell> column(int index) {
            return rows.stream().map(r -> r.get(index)).collect(Collectors.toList());
        }
    }

    protected Rows query(String sql) throws SQLException {
        trace.add(sql);
        lastQuery = sql;
        if (state.getOptions().logEachSelect()) {
            state.getLogger().writeCurrent(sql);
        }
        Rows result = new Rows();
        try (Statement s = state.getConnection().createStatement()) {
            s.setQueryTimeout(60);
            try (ResultSet rs = s.executeQuery(sql)) {
                int n = rs.getMetaData().getColumnCount();
                while (rs.next()) {
                    List<Cell> row = new ArrayList<>(n);
                    for (int i = 1; i <= n; i++) {
                        row.add(ad.read(rs, i));
                    }
                    result.rows.add(row);
                }
            }
        }
        return result;
    }

    /** Runs a query whose failure makes the whole check meaningless (for example the helper query). */
    protected Rows queryOrIgnore(String sql) {
        try {
            return query(sql);
        } catch (SQLException e) {
            WindowStats.count(name + " | ignored (error in setup query)");
            throw new IgnoreMeException();
        }
    }

    protected void execute(String sql) throws SQLException {
        trace.add(sql);
        if (state.getOptions().logEachSelect()) {
            state.getLogger().writeCurrent(sql);
        }
        try (Statement s = state.getConnection().createStatement()) {
            s.execute(sql);
        }
    }

    /**
     * Runs the two sides of a comparison. Both failing is not a finding; exactly one failing is a finding unless the
     * message is an expected error.
     */
    protected Rows[] queryBoth(String q1, String q2, String what) {
        if (!WindowStats.SIDE.isEmpty()) {
            // coverage measurement: run only Q, only Q', or neither (setup only); nothing is compared
            String only = "Q".equals(WindowStats.SIDE) ? q1 : "QPRIME".equals(WindowStats.SIDE) ? q2 : null;
            try {
                if (only != null) {
                    query(only);
                }
            } catch (SQLException e) {
                WindowStats.count(name + " | side query failed");
            }
            WindowStats.compared(name);
            throw new IgnoreMeException();
        }
        Rows r1 = null;
        Rows r2 = null;
        String e1 = null;
        String e2 = null;
        try {
            r1 = query(q1);
        } catch (SQLException e) {
            e1 = String.valueOf(e.getMessage());
        }
        try {
            r2 = query(q2);
        } catch (SQLException e) {
            e2 = String.valueOf(e.getMessage());
        }
        if (e1 == null && e2 == null) {
            return new Rows[] { r1, r2 };
        }
        if (e1 != null && e2 != null) {
            WindowStats.count(name + " | ignored (both sides fail)");
            throw new IgnoreMeException();
        }
        String message = e1 != null ? e1 : e2;
        if (errors.errorIsExpected(message)) {
            WindowStats.count(name + " | ignored (expected error on one side)");
            throw new IgnoreMeException();
        }
        mismatch(what + " / only one side fails", (e1 != null ? "first" : "second") + " query fails: " + message);
        throw new IgnoreMeException();
    }

    // ---------------------------------------------------------------- comparison

    private static final Comparator<List<Cell>> ROW_ORDER = (a, b) -> {
        for (int i = 0; i < Math.min(a.size(), b.size()); i++) {
            Cell x = a.get(i);
            Cell y = b.get(i);
            int c = Integer.compare(x.cls, y.cls);
            if (c == 0 && x.cls == Cell.NUMERIC) {
                c = Double.compare(x.num, y.num);
                if (c == 0 && x.canon != null && y.canon != null) {
                    c = x.canon.compareTo(y.canon);
                }
            } else if (c == 0) {
                // no null check needed: canon is null only for an inexact numeric, handled above
                c = x.canon.compareTo(y.canon);
            }
            if (c != 0) {
                return c;
            }
        }
        return Integer.compare(a.size(), b.size());
    };

    protected static boolean sameRow(List<Cell> a, List<Cell> b) {
        if (a.size() != b.size()) {
            return false;
        }
        for (int i = 0; i < a.size(); i++) {
            if (!a.get(i).same(b.get(i))) {
                return false;
            }
        }
        return true;
    }

    protected static boolean sameMultiset(Rows a, Rows b) {
        if (a.rows.size() != b.rows.size()) {
            return false;
        }
        List<List<Cell>> x = new ArrayList<>(a.rows);
        List<List<Cell>> y = new ArrayList<>(b.rows);
        x.sort(ROW_ORDER);
        y.sort(ROW_ORDER);
        for (int i = 0; i < x.size(); i++) {
            if (!sameRow(x.get(i), y.get(i))) {
                return false;
            }
        }
        return true;
    }

    /** Like {@link #sameMultiset(Rows, Rows)}, with the error bounds of rule R8 for the last column. */
    protected static boolean sameMultiset(Rows a, Rows b, Map<Double, Double> lastColumnBound) {
        if (a.rows.size() != b.rows.size()) {
            return false;
        }
        double largest = lastColumnBound.values().stream().mapToDouble(Double::doubleValue).max().orElse(0);
        List<List<Cell>> x = new ArrayList<>(a.rows);
        List<List<Cell>> y = new ArrayList<>(b.rows);
        x.sort(ROW_ORDER);
        y.sort(ROW_ORDER);
        for (int i = 0; i < x.size(); i++) {
            List<Cell> p = x.get(i);
            List<Cell> q = y.get(i);
            int last = p.size() - 1;
            if (p.size() != q.size() || last < 0 || !sameRow(p.subList(0, last), q.subList(0, last))) {
                return false;
            }
            Cell v = p.get(last);
            Cell w = q.get(last);
            if (v.same(w)) {
                continue;
            }
            if (v.cls != Cell.NUMERIC || w.cls != Cell.NUMERIC) {
                return false;
            }
            double bound = lastColumnBound.getOrDefault(w.num, largest);
            if (bound != Double.POSITIVE_INFINITY && !(Math.abs(v.num - w.num) <= bound)) {
                return false;
            }
        }
        return true;
    }

    protected static String show(Rows r) {
        List<List<Cell>> x = new ArrayList<>(r.rows);
        x.sort(ROW_ORDER);
        String s = x.stream().limit(12).map(Object::toString).collect(Collectors.joining(" "));
        return r.rows.size() + " rows: " + s + (r.rows.size() > 12 ? " ..." : "");
    }

    /** Records a finding. Throws AssertionError (the SQLancer convention) unless -Dwindow.onMismatch=log. */
    protected void mismatch(String category, String detail) {
        if (WindowStats.CONTROL && !category.contains("only one side fails")) {
            // generator-only control: the same queries run, but results are not compared
            WindowStats.compared(name);
            throw new IgnoreMeException();
        }
        StringBuilder sb = new StringBuilder(detail).append('\n');
        for (String sql : trace) {
            sb.append(sql).append(";\n");
            state.getState().getLocalState().log(sql);
        }
        WindowStats.finding(name, category, sb.toString());
        WindowStats.compared(name);
        if (WindowStats.THROW_ON_MISMATCH) {
            throw new AssertionError(name + " | " + category + "\n" + sb);
        }
        throw new IgnoreMeException();
    }

    // ---------------------------------------------------------------- shared query parts

    protected String predicate(List<Table> tables) {
        if (Randomly.getBoolean()) {
            return "1=1";
        }
        try {
            return ad.randomPredicate(tables);
        } catch (IgnoreMeException e) {
            return "1=1";
        }
    }

    protected static String selectList(List<String> exprs, String prefix) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < exprs.size(); i++) {
            sb.append(i == 0 ? "" : ", ").append(exprs.get(i)).append(" AS ").append(prefix).append(i);
        }
        return sb.toString();
    }

    protected static String names(String qualifier, String prefix, int n) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < n; i++) {
            sb.append(i == 0 ? "" : ", ").append(qualifier).append(prefix).append(i);
        }
        return sb.toString();
    }
}
