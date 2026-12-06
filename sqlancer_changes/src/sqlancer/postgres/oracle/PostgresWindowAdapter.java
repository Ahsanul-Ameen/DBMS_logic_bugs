package sqlancer.postgres.oracle;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.common.oracle.window.WindowAdapter;
import sqlancer.common.query.ExpectedErrors;
import sqlancer.postgres.PostgresGlobalState;
import sqlancer.postgres.PostgresSchema.PostgresColumn;
import sqlancer.postgres.PostgresSchema.PostgresDataType;
import sqlancer.postgres.PostgresSchema.PostgresTable;
import sqlancer.postgres.PostgresVisitor;
import sqlancer.postgres.gen.PostgresCommon;
import sqlancer.postgres.gen.PostgresExpressionGenerator;

public class PostgresWindowAdapter implements WindowAdapter {

    private static final List<String> TEXT_TYPES = Arrays.asList("text", "varchar", "bpchar", "name");
    private static final List<String> INT_TYPES = Arrays.asList("int2", "int4", "int8", "oid");
    private static final List<String> FLOAT_TYPES = Arrays.asList("float4", "float8");

    private final PostgresGlobalState state;

    public PostgresWindowAdapter(PostgresGlobalState state) {
        this.state = state;
    }

    @Override
    public String dbms() {
        return "postgres";
    }

    /**
     * Rule R3: a text value with a zero byte (to_char(1, '9.') on PostgreSQL master before 2026-10-20, bug #19771)
     * reaches the client cut at that byte, and no literal can hold it.
     */
    @Override
    public String notSentUnchanged(Col column) {
        if (column.kind != Kind.TEXT) {
            return null;
        }
        String text = "(" + column.ref() + ")::text";
        return "octet_length(" + text + ") <> octet_length(" + text + "::cstring::text)";
    }

    @Override
    public Table pickTable() {
        List<PostgresTable> tables = state.getSchema().getDatabaseTables().stream()
                .filter(t -> !t.isView() && t.getNrRows(state) > 0).collect(Collectors.toList());
        if (tables.isEmpty()) {
            throw new IgnoreMeException();
        }
        PostgresTable t = Randomly.fromList(tables);
        List<Col> cols = new ArrayList<>();
        for (PostgresColumn c : t.getColumns()) {
            Kind kind;
            switch (c.getType()) {
            case INT:
                kind = Kind.INT;
                break;
            case DECIMAL:
                kind = Kind.EXACT;
                break;
            case FLOAT:
            case REAL:
                kind = Kind.FLOAT;
                break;
            case TEXT:
                kind = Kind.TEXT;
                break;
            case BOOLEAN:
                kind = Kind.BOOL;
                break;
            default:
                kind = Kind.OTHER;
            }
            cols.add(new Col(t.getName(), c.getName(), kind));
        }
        // rule R5: no rowid; tableoid + ctid identify a row, also in partitioned or inherited tables
        return new Table(t.getName(), cols, Arrays.asList(t.getName() + ".tableoid", t.getName() + ".ctid"));
    }

    @Override
    public String randomPredicate(List<Table> tables) {
        List<PostgresColumn> columns = new ArrayList<>();
        for (Table t : tables) {
            columns.addAll(state.getSchema().getDatabaseTable(t.name).getColumns());
        }
        return PostgresVisitor.asString(new PostgresExpressionGenerator(state).setColumns(columns)
                .generateExpression(PostgresDataType.BOOLEAN));
    }

    @Override
    public String nullSafeEq(String left, String right) {
        return left + " IS NOT DISTINCT FROM " + right;
    }

    @Override
    public Cell read(ResultSet rs, int column) throws SQLException {
        String type = rs.getMetaData().getColumnTypeName(column);
        // the JDBC driver reports a column with a sequence default as "serial", which is not a type name
        if (type.endsWith("serial")) {
            type = "smallserial".equals(type) ? "int2" : "bigserial".equals(type) ? "int8" : "int4";
        }
        String s = rs.getString(column);
        if (s == null) {
            // rule R3: a bare NULL is typed "unknown" and an all-NULL CASE becomes text, so NULL carries its type
            return Cell.ofNull("NULL::" + type);
        }
        // the text form sent by the server reads back as the same value for every type used here
        String lit = "'" + s.replace("'", "''") + "'::" + type;
        if (INT_TYPES.contains(type)) {
            return Cell.ofExact(lit, s, Double.parseDouble(s));
        }
        if ("numeric".equals(type)) {
            if ("NaN".equals(s) || s.endsWith("Infinity")) {
                return Cell.ofOther(lit, "N:" + s, false);
            }
            BigDecimal d = new BigDecimal(s).stripTrailingZeros();
            if (d.scale() <= 0) {
                // 1, 1.0 and 1.00 are the same numeric value (rule R6)
                return Cell.ofExact(lit, d.toPlainString(), d.doubleValue());
            }
            return Cell.ofInexact(lit, d.doubleValue());
        }
        if (FLOAT_TYPES.contains(type)) {
            return Cell.ofInexact(lit, Double.parseDouble(s), "float4".equals(type));
        }
        return Cell.ofOther(lit, type + ":" + s, TEXT_TYPES.contains(type));
    }

    @Override
    public boolean looselyTyped() {
        return false;
    }

    @Override
    public String exactInt(Table table) {
        List<Col> ints = table.cols.stream().filter(c -> c.kind == Kind.INT).collect(Collectors.toList());
        if (!ints.isEmpty() && Randomly.getBoolean()) {
            return "(" + Randomly.fromList(ints).ref() + " % 1000)";
        }
        return "(length(" + Randomly.fromList(table.cols).ref() + "::text) % 1000)";
    }

    @Override
    public String binaryCollate(String expr) {
        return "(" + expr + " COLLATE \"C\")";
    }

    @Override
    public boolean nullsFirst(boolean descending) {
        return descending; // NULL is the largest value
    }

    @Override
    public List<String> distinguishingFilters(Col p) {
        String text = p.ref() + "::text";
        // the comparisons name the "C" collation: under the column's own case-insensitive collation 'A' = lower('A')
        List<String> filters = new ArrayList<>(Arrays.asList(text + " LIKE '%.0'", text + " LIKE '%0'",
                binaryCollate(text) + " = lower(" + text + ")", binaryCollate(text) + " = upper(" + text + ")",
                text + " LIKE '-%'", "length(" + text + ") % 2 = 0"));
        if (p.kind == Kind.EXACT) {
            filters.add("scale(" + p.ref() + ") = 0");
            filters.add("scale(" + p.ref() + ") > 1");
        }
        return filters;
    }

    @Override
    public Designed designedTable() {
        int mode = (int) Randomly.getNotCachedInteger(0, 3);
        String type;
        List<String> values;
        Kind kind;
        List<String> setup = new ArrayList<>();
        if (mode == 0) {
            // numeric keeps the scale: 1, 1.0 and 1.00 are equal but print differently
            type = "numeric";
            kind = Kind.EXACT;
            values = Arrays.asList("1", "1.0", "1.00", "2", "2.0", "3");
        } else if (mode == 1) {
            setup.add("CREATE COLLATION IF NOT EXISTS wci (provider = icu, locale = 'und-u-ks-level2', "
                    + "deterministic = false)");
            type = "text COLLATE wci";
            kind = Kind.TEXT;
            values = Arrays.asList("'a'", "'A'", "'b'", "'B'", "'c'");
        } else {
            type = "float8";
            kind = Kind.FLOAT;
            values = Arrays.asList("'0'::float8", "'-0'::float8", "1", "2");
        }
        setup.add("DROP TABLE IF EXISTS " + DESIGNED);
        setup.add("CREATE TEMP TABLE " + DESIGNED + "(id int PRIMARY KEY, p " + type + ", o int, v int, f float8)");
        for (String[] r : WindowAdapter.designedRows(values)) {
            setup.add("INSERT INTO " + DESIGNED + " VALUES (" + String.join(", ", r) + ")");
        }
        List<Col> cols = Arrays.asList(new Col(DESIGNED, "id", Kind.INT), new Col(DESIGNED, "p", kind),
                new Col(DESIGNED, "o", Kind.INT), new Col(DESIGNED, "v", Kind.INT), new Col(DESIGNED, "f", Kind.FLOAT));
        return new Designed(new Table(DESIGNED, cols, Arrays.asList(DESIGNED + ".tableoid", DESIGNED + ".ctid")),
                setup);
    }

    @Override
    public boolean supports(Feature feature) {
        return true;
    }

    @Override
    public void addExpectedErrors(ExpectedErrors errors) {
        PostgresCommon.addCommonExpressionErrors(errors);
        PostgresCommon.addCommonFetchErrors(errors);
        PostgresCommon.addCommonRangeExpressionErrors(errors);
        errors.addAllRegexes(PostgresCommon.getCommonExpressionRegexErrors());
        errors.add("out of range");
        errors.add("division by zero");
        errors.add("canceling statement due to statement timeout");
        errors.add("RANGE with offset PRECEDING/FOLLOWING is not supported");
        errors.add("invalid preceding or following size in window function");
        errors.add("argument of nth_value must be greater than zero");
        errors.add("argument of ntile must be greater than zero");
    }
}
