package sqlancer.duckdb.test;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;

import sqlancer.IgnoreMeException;
import sqlancer.Randomly;
import sqlancer.common.oracle.window.WindowAdapter;
import sqlancer.common.query.ExpectedErrors;
import sqlancer.duckdb.DuckDBErrors;
import sqlancer.duckdb.DuckDBProvider.DuckDBGlobalState;
import sqlancer.duckdb.DuckDBSchema.DuckDBColumn;
import sqlancer.duckdb.DuckDBSchema.DuckDBTable;
import sqlancer.duckdb.DuckDBToStringVisitor;
import sqlancer.duckdb.gen.DuckDBExpressionGenerator;

public class DuckDBWindowAdapter implements WindowAdapter {

    private static final List<String> INT_TYPES = Arrays.asList("TINYINT", "SMALLINT", "INTEGER", "BIGINT", "HUGEINT",
            "UTINYINT", "USMALLINT", "UINTEGER", "UBIGINT");

    private final DuckDBGlobalState state;

    public DuckDBWindowAdapter(DuckDBGlobalState state) {
        this.state = state;
    }

    @Override
    public String dbms() {
        return "duckdb";
    }

    @Override
    public Table pickTable() {
        List<DuckDBTable> tables = state.getSchema().getDatabaseTables().stream()
                .filter(t -> !t.isView() && t.getNrRows(state) > 0).collect(Collectors.toList());
        if (tables.isEmpty()) {
            throw new IgnoreMeException();
        }
        DuckDBTable t = Randomly.fromList(tables);
        List<Col> cols = new ArrayList<>();
        for (DuckDBColumn c : t.getColumns()) {
            Kind kind;
            switch (c.getType().getPrimitiveDataType()) {
            case INT:
                kind = Kind.INT;
                break;
            case FLOAT:
                kind = Kind.FLOAT;
                break;
            case VARCHAR:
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
        return new Table(t.getName(), cols, Collections.singletonList(t.getName() + ".rowid"));
    }

    @Override
    public String randomPredicate(List<Table> tables) {
        List<DuckDBColumn> columns = new ArrayList<>();
        for (Table t : tables) {
            columns.addAll(state.getSchema().getDatabaseTable(t.name).getColumns());
        }
        return DuckDBToStringVisitor
                .asString(new DuckDBExpressionGenerator(state).setColumns(columns).generateExpression());
    }

    @Override
    public String nullSafeEq(String left, String right) {
        return left + " IS NOT DISTINCT FROM " + right;
    }

    @Override
    public Cell read(ResultSet rs, int column) throws SQLException {
        String type = rs.getMetaData().getColumnTypeName(column);
        String s = rs.getString(column);
        if (s == null) {
            return Cell.ofNull("CAST(NULL AS " + type + ")");
        }
        String lit = "CAST('" + s.replace("'", "''") + "' AS " + type + ")";
        if (INT_TYPES.contains(type)) {
            return Cell.ofExact(lit, s, Double.parseDouble(s));
        }
        if ("DOUBLE".equals(type) || "FLOAT".equals(type)) {
            double d = rs.getDouble(column);
            // -0.0 keeps its sign in the literal; the comparison treats it as 0, like the engine's "="
            return Cell.ofInexact(lit, d == 0 ? 0.0 : d, "FLOAT".equals(type));
        }
        if (type.startsWith("DECIMAL")) {
            BigDecimal d = new BigDecimal(s).stripTrailingZeros();
            return d.scale() <= 0 ? Cell.ofExact(lit, d.toPlainString(), d.doubleValue())
                    : Cell.ofInexact(lit, d.doubleValue());
        }
        return Cell.ofOther(lit, type + ":" + s, "VARCHAR".equals(type));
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
        return "(length(CAST(" + Randomly.fromList(table.cols).ref() + " AS VARCHAR)) % 1000)";
    }

    @Override
    public String binaryCollate(String expr) {
        return "(" + expr + " COLLATE \"binary\")";
    }

    @Override
    public boolean nullsFirst(boolean descending) {
        return false; // NULLS LAST is the default for ASC and for DESC
    }

    @Override
    public List<String> distinguishingFilters(Col p) {
        String text = "CAST(" + p.ref() + " AS VARCHAR)";
        List<String> filters = new ArrayList<>(Arrays.asList(text + " LIKE '%.0'", text + " LIKE '-%'",
                "ascii(" + text + ") < 91", "length(" + text + ") % 2 = 0"));
        if (p.kind == Kind.FLOAT) {
            filters.add("signbit(" + p.ref() + ")");
        }
        if (p.kind == Kind.TEXT) {
            filters.add(binaryCollate(p.ref()) + " = lower(" + p.ref() + ")");
        }
        return filters;
    }

    @Override
    public Designed designedTable() {
        boolean text = Randomly.getBoolean();
        // DECIMAL merges 1 / 1.0 / 1.00 into one value, so numeric twins are 0.0 and -0.0 in a DOUBLE column
        List<String> values = text ? Arrays.asList("'a'", "'A'", "'b'", "'B'", "'c'")
                : Arrays.asList("0.0", "CAST('-0.0' AS DOUBLE)", "1.0", "2.0");
        List<String> setup = new ArrayList<>();
        setup.add("DROP TABLE IF EXISTS " + DESIGNED);
        setup.add("CREATE TEMP TABLE " + DESIGNED + "(id INTEGER, p " + (text ? "VARCHAR COLLATE NOCASE" : "DOUBLE")
                + ", o INTEGER, v INTEGER, f DOUBLE)");
        for (String[] r : WindowAdapter.designedRows(values)) {
            setup.add("INSERT INTO " + DESIGNED + " VALUES (" + String.join(", ", r) + ")");
        }
        List<Col> cols = Arrays.asList(new Col(DESIGNED, "id", Kind.INT),
                new Col(DESIGNED, "p", text ? Kind.TEXT : Kind.FLOAT), new Col(DESIGNED, "o", Kind.INT),
                new Col(DESIGNED, "v", Kind.INT), new Col(DESIGNED, "f", Kind.FLOAT));
        return new Designed(new Table(DESIGNED, cols, Collections.singletonList(DESIGNED + ".rowid")), setup);
    }

    @Override
    public boolean supports(Feature feature) {
        return true;
    }

    @Override
    public void addExpectedErrors(ExpectedErrors errors) {
        DuckDBErrors.addExpressionErrors(errors);
        DuckDBErrors.addGroupByErrors(errors);
        errors.addAllRegexes(DuckDBErrors.getExpressionErrorsRegex());
        errors.add("Out of Range");
        errors.add("Conversion Error");
        errors.add("Invalid Input Error");
        errors.add("not implemented");
        errors.add("Not implemented");
        errors.add("Binder Error");
        errors.add("Parser Error");
        errors.add("Catalog Error");
    }
}
