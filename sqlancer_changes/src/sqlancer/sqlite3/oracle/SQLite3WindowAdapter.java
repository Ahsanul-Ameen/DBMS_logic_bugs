package sqlancer.sqlite3.oracle;

import java.nio.charset.StandardCharsets;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.common.oracle.window.WindowAdapter;
import sqlancer.common.query.ExpectedErrors;
import sqlancer.sqlite3.SQLite3Errors;
import sqlancer.sqlite3.SQLite3GlobalState;
import sqlancer.sqlite3.SQLite3Visitor;
import sqlancer.sqlite3.gen.SQLite3ExpressionGenerator;
import sqlancer.sqlite3.schema.SQLite3Schema.SQLite3Column;
import sqlancer.sqlite3.schema.SQLite3Schema.SQLite3Table;

public class SQLite3WindowAdapter implements WindowAdapter {

    private final SQLite3GlobalState state;
    private String encoding;

    public SQLite3WindowAdapter(SQLite3GlobalState state) {
        this.state = state;
    }

    @Override
    public String dbms() {
        return "sqlite3";
    }

    private List<SQLite3Table> candidates() {
        // views and virtual tables have no usable rowid, and neither do WITHOUT ROWID tables
        return state.getSchema().getDatabaseTablesWithoutViewsWithoutVirtualTables().stream()
                .filter(t -> !t.hasWithoutRowid() && t.getNrRows(state) > 0).collect(Collectors.toList());
    }

    @Override
    public Table pickTable() {
        List<SQLite3Table> tables = candidates();
        if (tables.isEmpty()) {
            throw new IgnoreMeException();
        }
        SQLite3Table t = Randomly.fromList(tables);
        List<Col> cols = new ArrayList<>();
        for (SQLite3Column c : t.getColumns()) {
            Kind kind;
            switch (c.getType()) {
            case INT:
                kind = Kind.INT;
                break;
            case REAL:
                kind = Kind.FLOAT;
                break;
            case TEXT:
                kind = Kind.TEXT;
                break;
            default:
                kind = Kind.OTHER;
            }
            cols.add(new Col(t.getName(), c.getName(), kind));
        }
        // rule R5: a bare "rowid" is ambiguous in a join, so the key is always qualified with the table name
        return new Table(t.getName(), cols, Collections.singletonList(t.getName() + ".rowid"));
    }

    @Override
    public String randomPredicate(List<Table> tables) {
        List<SQLite3Column> columns = new ArrayList<>();
        for (Table t : tables) {
            columns.addAll(state.getSchema().getDatabaseTable(t.name).getColumns());
        }
        return SQLite3Visitor.asString(
                new SQLite3ExpressionGenerator(state).setColumns(columns).deterministicOnly().generateExpression());
    }

    @Override
    public String nullSafeEq(String left, String right) {
        return left + " IS " + right;
    }

    @Override
    public Cell read(ResultSet rs, int column) throws SQLException {
        Object v = rs.getObject(column);
        if (v == null) {
            return Cell.ofNull("NULL");
        }
        if (v instanceof Integer || v instanceof Long || v instanceof Short) {
            long l = ((Number) v).longValue();
            // the most negative integer cannot be written as a literal: -9223372036854775808 parses as a real
            String lit = l == Long.MIN_VALUE ? "(-9223372036854775807 - 1)" : Long.toString(l);
            return Cell.ofExact(lit, Long.toString(l), l);
        }
        if (v instanceof Double || v instanceof Float) {
            double d = ((Number) v).doubleValue();
            String lit;
            if (Double.isInfinite(d)) {
                lit = d > 0 ? "9e999" : "-9e999";
            } else {
                lit = Double.toString(d); // shortest text that reads back as the same double (rule R3)
            }
            return Cell.ofInexact(lit, d);
        }
        if (v instanceof byte[]) {
            StringBuilder hex = new StringBuilder();
            for (byte b : (byte[]) v) {
                hex.append(String.format("%02X", b));
            }
            return Cell.ofOther("X'" + hex + "'", "B:" + hex, false);
        }
        String s = v.toString();
        String quoted = "'" + s.replace("'", "''") + "'";
        // rule R3: text with invalid bytes (X'FF' || 0.5) is changed by the driver, so it is written as a blob cast
        if (utf8()) {
            // printable ASCII keeps the quoted form
            byte[] raw = rs.getBytes(column);
            boolean printable = true;
            if (raw != null) {
                for (byte b : raw) {
                    int u = b & 0xFF;
                    if (u < 0x20 || u > 0x7E) {
                        printable = false;
                        break;
                    }
                }
            }
            if (!printable) {
                StringBuilder hex = new StringBuilder();
                for (byte b : raw) {
                    hex.append(String.format("%02X", b));
                }
                return Cell.ofOther("CAST(X'" + hex + "' AS TEXT)", "TX:" + hex, true);
            }
            return Cell.ofOther(quoted, "T:" + s, true);
        }
        // UTF-16 database: the bytes are not the stored ones, so only valid text gets an (exact) quoted literal
        if (s.indexOf('\uFFFD') >= 0 || s.indexOf('\0') >= 0 || !StandardCharsets.UTF_8.newEncoder().canEncode(s)) {
            return Cell.ofTextWithoutLiteral(quoted, "T:" + s);
        }
        return Cell.ofOther(quoted, "T:" + s, true);
    }

    /** The text encoding of the database; it is fixed once the database has content. */
    private boolean utf8() throws SQLException {
        if (encoding == null) {
            try (Statement st = state.getConnection().createStatement();
                    ResultSet r = st.executeQuery("PRAGMA encoding")) {
                encoding = r.next() ? r.getString(1) : "UTF-8";
            }
        }
        return "UTF-8".equalsIgnoreCase(encoding);
    }

    @Override
    public boolean looselyTyped() {
        return true;
    }

    @Override
    public String exactInt(Table table) {
        return "(CAST(" + Randomly.fromList(table.cols).ref() + " AS INTEGER) % 1000)";
    }

    @Override
    public String binaryCollate(String expr) {
        return "(" + expr + " COLLATE BINARY)";
    }

    @Override
    public boolean nullsFirst(boolean descending) {
        return !descending; // NULL is the smallest value
    }

    @Override
    public List<String> distinguishingFilters(Col p) {
        String c = p.ref();
        String text = "CAST(" + c + " AS TEXT)";
        return Arrays.asList("typeof(" + c + ") = 'real'", "typeof(" + c + ") = 'integer'",
                "typeof(" + c + ") = 'text'", text + " LIKE '%.0'", text + " COLLATE BINARY = lower(" + text + ")",
                text + " COLLATE BINARY = upper(" + text + ")", "length(" + text + ") = length(rtrim(" + text + "))",
                "quote(" + c + ") = quote(CAST(" + c + " AS INTEGER))");
    }

    @Override
    public Designed designedTable() {
        boolean text = Randomly.getBoolean();
        // a column without a declared type keeps 1 and 1.0 as different values that compare equal
        List<String> values = text ? Arrays.asList("'a'", "'A'", "'b'", "'B'", "'c'")
                : Arrays.asList("1", "1.0", "2", "2.0", "3", "3.0");
        List<String> setup = new ArrayList<>();
        setup.add("DROP TABLE IF EXISTS " + DESIGNED);
        setup.add("CREATE TEMP TABLE " + DESIGNED + "(id INTEGER PRIMARY KEY, p" + (text ? " TEXT COLLATE NOCASE" : "")
                + ", o INTEGER, v INTEGER, f REAL)");
        for (String[] r : WindowAdapter.designedRows(values)) {
            setup.add("INSERT INTO " + DESIGNED + " VALUES (" + String.join(", ", r) + ")");
        }
        List<Col> cols = Arrays.asList(new Col(DESIGNED, "id", Kind.INT),
                new Col(DESIGNED, "p", text ? Kind.TEXT : Kind.OTHER), new Col(DESIGNED, "o", Kind.INT),
                new Col(DESIGNED, "v", Kind.INT), new Col(DESIGNED, "f", Kind.FLOAT));
        return new Designed(new Table(DESIGNED, cols, Collections.singletonList(DESIGNED + ".rowid")), setup);
    }

    @Override
    public boolean supports(Feature feature) {
        return true;
    }

    @Override
    public void addExpectedErrors(ExpectedErrors errors) {
        SQLite3Errors.addExpectedExpressionErrors(errors);
        SQLite3Errors.addQueryErrors(errors);
        SQLite3Errors.addMatchQueryErrors(errors);
        errors.add("integer overflow");
        errors.add("misuse of window function");
        errors.add("misuse of aggregate");
        errors.add("frame starting offset must be a non-negative");
        errors.add("frame ending offset must be a non-negative");
        errors.add("second argument to nth_value must be a positive integer");
        errors.add("interrupted");
    }
}
