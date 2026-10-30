import java.sql.*;
public class Lit {
    public static void main(String[] a) throws Exception {
        try (Connection c = DriverManager.getConnection("jdbc:sqlite::memory:"); Statement s = c.createStatement()) {
            s.execute("CREATE TABLE t0(c0)");
            s.execute("INSERT INTO t0 VALUES (X'FF' || 0.53031052163339454), ('Zc'), ('Zc')");
            try (ResultSet r = s.executeQuery("SELECT typeof(c0), hex(c0), c0, COUNT(*) FROM t0 GROUP BY c0")) {
                while (r.next()) {
                    String v = r.getString(3);
                    String lit = "'" + v.replace("'", "''") + "'";
                    try (Statement s2 = c.createStatement(); ResultSet r2 = s2.executeQuery("SELECT COUNT(*) FROM t0 WHERE c0 IS " + lit)) {
                        r2.next();
                        System.out.println("type " + r.getString(1) + ", stored bytes " + r.getString(2) + ", group of " + r.getInt(4)
                                + " row(s); literal " + lit + " matches " + r2.getInt(1) + " row(s)");
                    }
                }
            }
        }
    }
}
