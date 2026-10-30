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
import sqlancer.common.oracle.window.WindowAdapter.Table;
import sqlancer.common.oracle.window.WindowGen.OrderTerm;

/**
 * Peer-group comparison (approach 3): Q orders tied rows freely, Q' fixes or changes their order. Row values may
 * differ; the multiset of values within each group of tied rows may not. Rule R10: only functions that depend on a
 * row's position alone (ROW_NUMBER, NTILE, a running COUNT over ROWS) are compared this way.
 */
public class WindowPeerGroupOracle<G extends SQLGlobalState<?, ?>> extends WindowOracleBase<G> {

    public WindowPeerGroupOracle(G state, WindowAdapter ad) {
        super(state, ad, "PEER");
    }

    @Override
    protected void doCheck() throws SQLException {
        Table t = ad.pickTable();
        WindowGen gen = new WindowGen(ad, t.cols);
        String pred = predicate(Collections.singletonList(t));
        List<Col> pc = Randomly.getBoolean() ? gen.partitionCols() : Collections.emptyList();
        String pl = pc.stream().map(Col::ref).collect(Collectors.joining(", "));
        String p = pc.isEmpty() ? "" : "PARTITION BY " + pl + " ";
        List<OrderTerm> terms = gen.orderTerms(false);
        String o = terms.stream().map(OrderTerm::sql).collect(Collectors.joining(", "));
        String keys = String.join(", ", t.keys);

        String call;
        String frame = "";
        switch ((int) Randomly.getNotCachedInteger(0, 3)) {
        case 0:
            call = "ROW_NUMBER()";
            break;
        case 1:
            call = "COUNT(*)";
            frame = " ROWS UNBOUNDED PRECEDING";
            break;
        default:
            call = "NTILE(" + Randomly.getNotCachedInteger(1, 5) + ")";
        }
        // the group of tied rows: same partition values and same ORDER BY values
        String peerId = "DENSE_RANK() OVER (ORDER BY " + (pc.isEmpty() ? "" : pl + ", ") + o + ")";
        String noTiebreak = call + " OVER (" + p + "ORDER BY " + o + frame + ")";
        String q = "SELECT " + keys + ", " + peerId + ", " + noTiebreak + " FROM " + t.name + " WHERE " + pred;

        String variant;
        String q2;
        int v = (int) Randomly.getNotCachedInteger(0, 3);
        if (v == 0) {
            variant = "tiebreaker ascending";
            q2 = "SELECT " + keys + ", " + peerId + ", " + call + " OVER (" + p + "ORDER BY " + o + ", " + keys + frame
                    + ") FROM " + t.name + " WHERE " + pred;
        } else if (v == 1) {
            variant = "tiebreaker descending";
            String desc = t.keys.stream().map(k -> k + " DESC").collect(Collectors.joining(", "));
            q2 = "SELECT " + keys + ", " + peerId + ", " + call + " OVER (" + p + "ORDER BY " + o + ", " + desc + frame
                    + ") FROM " + t.name + " WHERE " + pred;
        } else {
            variant = "input rows re-sorted";
            // same window, but the rows reach it from a sorted subquery that keeps the table's name
            List<String> wk = new ArrayList<>();
            for (int i = 0; i < t.keys.size(); i++) {
                wk.add(t.name + ".wk" + i);
            }
            String sub = "(SELECT " + selectList(t.keys, "wk") + ", " + t.name + ".* FROM " + t.name + " WHERE " + pred
                    + " ORDER BY " + gen.anyCol().ref() + (Randomly.getBoolean() ? " DESC" : "") + ") AS " + t.name;
            q2 = "SELECT " + String.join(", ", wk) + ", " + peerId + ", " + noTiebreak + " FROM " + sub;
        }
        Rows[] r = queryBoth(q, q2, variant);
        int k = t.keys.size();
        if (r[0].rows.size() > MAX_ROWS * 4) {
            throw new IgnoreMeException();
        }
        // peer-group view: (peer id, value) without the row key
        Rows a = strip(r[0], k);
        Rows b = strip(r[1], k);
        boolean perRowSame = sameMultiset(r[0], r[1]);
        WindowStats.count(name + " | " + (perRowSame ? "per-row result also equal" : "per-row result differs (ties)"));
        WindowStats.count(name + " | rows " + WindowStats.bucket(r[0].rows.size()));
        if (!sameMultiset(a, b)) {
            mismatch(call + " / " + variant, "Q  -> " + show(a) + "\nQ' -> " + show(b));
        }
    }

    private static Rows strip(Rows r, int keyColumns) {
        Rows out = new Rows();
        for (List<Cell> row : r.rows) {
            out.rows.add(row.subList(keyColumns, row.size()));
        }
        return out;
    }
}
