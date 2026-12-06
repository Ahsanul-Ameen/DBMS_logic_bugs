package sqlancer.common.oracle.window;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Random;

import sqlancer.Randomly;
import sqlancer.common.query.ExpectedErrors;

/** What the window oracles need to know about one DBMS: its tables, row keys, literals and comparisons. */
public interface WindowAdapter {

    enum Kind {
        INT, EXACT, FLOAT, TEXT, BOOL, OTHER
    }

    enum Feature {
        GROUPS_FRAME, EXCLUDE, FILTER, NTH_VALUE, NULLS_ORDER, MATERIALIZED_CTE, NAMED_WINDOW
    }

    final class Col {
        public final String table;
        public final String name;
        public final Kind kind;

        public Col(String table, String name, Kind kind) {
            this.table = table;
            this.name = name;
            this.kind = kind;
        }

        public String ref() {
            return table + "." + name;
        }
    }

    final class Table {
        public final String name;
        public final List<Col> cols;
        /** Expressions that together identify one row of this table (soundness rule R5). */
        public final List<String> keys;

        public Table(String name, List<Col> cols, List<String> keys) {
            this.name = name;
            this.cols = cols;
            this.keys = keys;
        }
    }

    /** One value read from a result set. */
    final class Cell {
        public static final int NULL = 0;
        public static final int NUMERIC = 1;
        public static final int OTHER = 2;

        /** SQL literal that reproduces the value exactly, including its type (soundness rule R3). */
        public final String lit;
        /** Canonical text for exact comparison; null for an inexact numeric value. */
        public final String canon;
        public final Double num;
        public final int cls;
        public final boolean text;
        /** False if {@link #lit} does not reproduce the value (rule R3): it may be compared, not written into a query. */
        public final boolean exactLiteral;
        /** True for a single-precision floating-point value (PostgreSQL float4, DuckDB FLOAT); rule R8. */
        public final boolean single;

        private Cell(String lit, String canon, Double num, int cls, boolean text) {
            this(lit, canon, num, cls, text, true, false);
        }

        private Cell(String lit, String canon, Double num, int cls, boolean text, boolean exactLiteral) {
            this(lit, canon, num, cls, text, exactLiteral, false);
        }

        private Cell(String lit, String canon, Double num, int cls, boolean text, boolean exactLiteral,
                boolean single) {
            this.lit = lit;
            this.canon = canon;
            this.num = num;
            this.cls = cls;
            this.text = text;
            this.exactLiteral = exactLiteral;
            this.single = single;
        }

        public static Cell ofNull(String lit) {
            return new Cell(lit, "NULL", null, NULL, false);
        }

        public static Cell ofExact(String lit, String digits, double value) {
            return new Cell(lit, digits, value, NUMERIC, false);
        }

        public static Cell ofInexact(String lit, double value) {
            return ofInexact(lit, value, false);
        }

        /** A floating-point or fractional value: never a canonical text, even without a fraction (rule R8). */
        public static Cell ofInexact(String lit, double value, boolean single) {
            return new Cell(lit, null, value, NUMERIC, false, true, single);
        }

        public static Cell ofOther(String lit, String canon, boolean text) {
            return new Cell(lit, canon, null, OTHER, text);
        }

        /** A text value that the driver could not hand over unchanged, so no literal reproduces it. */
        public static Cell ofTextWithoutLiteral(String lit, String canon) {
            return new Cell(lit, canon, null, OTHER, true, false);
        }

        public boolean isNull() {
            return cls == NULL;
        }

        public boolean isInexact() {
            return cls == NUMERIC && canon == null;
        }

        /**
         * Value equality between two cells; this is where rule R6 is applied. Exact numerics compare by their
         * canonical text, so 1 and 1.0 are equal only because the adapters normalize that text first (for
         * example PostgresWindowAdapter uses stripTrailingZeros() and passes toPlainString() as the digits).
         * A numeric cell with no canonical text is inexact and falls back to {@link #close(double, double)}.
         */
        public boolean same(Cell o) {
            if (cls != o.cls) {
                return false;
            }
            if (cls == NUMERIC && (canon == null || o.canon == null)) {
                return close(num, o.num);
            }
            return canon.equals(o.canon);
        }

        public static boolean close(double a, double b) {
            if (Double.isNaN(a) || Double.isNaN(b)) {
                return Double.isNaN(a) && Double.isNaN(b);
            }
            if (Double.isInfinite(a) || Double.isInfinite(b)) {
                return a == b;
            }
            return Math.abs(a - b) <= 1e-9 * Math.max(Math.abs(a), Math.abs(b)) + 1e-12;
        }

        @Override
        public String toString() {
            return canon != null ? canon : String.valueOf(num);
        }
    }

    String dbms();

    /** A random non-empty base table that has a row key; throws IgnoreMeException if there is none. */
    Table pickTable();

    /** A random predicate over the columns of the given tables, with table-qualified column names. */
    String randomPredicate(List<Table> tables);

    /** Equality that treats NULL as a value (soundness rule R2). */
    String nullSafeEq(String left, String right);

    Cell read(ResultSet rs, int column) throws SQLException;

    /** True if any column can hold any type and every function accepts every column (SQLite). */
    boolean looselyTyped();

    /** A bounded exact integer expression over a random column of the table, or null if there is none. */
    String exactInt(Table table);

    /** The expression compared with a binary collation, so that equal-but-different texts cannot tie. */
    String binaryCollate(String expr);

    /** True if NULL sorts before every value when no NULLS FIRST / NULLS LAST is written. */
    boolean nullsFirst(boolean descending);

    /** Filters on a partition column that can tell apart values the partition treats as equal. */
    List<String> distinguishingFilters(Col partitionColumn);

    /**
     * A table for the fence oracle whose partition values are equal for PARTITION BY but distinguishable by a filter
     * (1 and 1.0, 'a' and 'A', 0.0 and -0.0). Called {@link #DESIGNED}; columns id, p, o, v, f.
     */
    final class Designed {
        public final Table table;
        public final List<String> setup;

        public Designed(Table table, List<String> setup) {
            this.table = table;
            this.setup = setup;
        }
    }

    String DESIGNED = "wtwin";

    Designed designedTable();

    /** Rows for the designed table: { id, partition value, o, v, f } as SQL text; twins come from the given pool. */
    static List<String[]> designedRows(List<String> partitionValues) {
        List<String[]> rows = new ArrayList<>();
        int n = (int) Randomly.getNotCachedInteger(4, 21);
        for (int i = 1; i <= n; i++) {
            String p = Randomly.getNotCachedInteger(0, 100) < 15 ? "NULL" : Randomly.fromList(partitionValues);
            String v = Randomly.getNotCachedInteger(0, 100) < 10 ? "NULL"
                    : Long.toString(Randomly.getNotCachedInteger(-5, 20));
            String f = Double.toString(Randomly.getNotCachedInteger(-1000, 1000) / 1000.0);
            rows.add(new String[] { Integer.toString(i), p, Long.toString(Randomly.getNotCachedInteger(1, 5)), v, f });
        }
        // random physical order
        Collections.shuffle(rows, new Random(Randomly.getNotCachedInteger(0, 1000000)));
        return rows;
    }

    boolean supports(Feature feature);

    /** True for a row whose value in this column the engine does not send unchanged, or null if none can be (R3). */
    default String notSentUnchanged(Col column) {
        return null;
    }

    void addExpectedErrors(ExpectedErrors errors);

    static List<Col> allColumns(List<Table> tables) {
        List<Col> cols = new ArrayList<>();
        for (Table t : tables) {
            cols.addAll(t.cols);
        }
        return cols;
    }
}
