package sqlancer.common.oracle.window;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.util.Map;
import java.util.TreeMap;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Counters shared by all window oracles, printed when the JVM exits.
 *
 * System properties:
 * <ul>
 * <li>window.log: file that receives the findings (default logs/window_findings.log)</li>
 * <li>window.logLimit: full findings written per category; later ones are only counted (default 50)</li>
 * <li>window.stats: file that receives the summary every minute and at exit</li>
 * <li>window.onMismatch: throw | log (default throw)</li>
 * <li>window.maxChecks: stop after this many completed comparisons</li>
 * <li>window.control: run the same queries without comparing results</li>
 * <li>window.side: Q | QPRIME runs only one side of every comparison (coverage measurement)</li>
 * <li>window.break: soundness rules to switch off (rule validation)</li>
 * </ul>
 */
public final class WindowStats {

    private static final Map<String, AtomicLong> COUNTERS = new ConcurrentHashMap<>();
    /** Seconds after the start at which each mismatch category was first seen. */
    private static final Map<String, Long> FIRST_SEEN = new ConcurrentHashMap<>();
    private static final AtomicLong COMPARED = new AtomicLong();
    private static final long START = System.currentTimeMillis();
    private static final Path LOG = Paths.get(System.getProperty("window.log", "logs/window_findings.log"));
    private static final String STATS = System.getProperty("window.stats");
    private static final long LOG_LIMIT = Long.getLong("window.logLimit", 50);
    private static final long MAX_CHECKS = Long.getLong("window.maxChecks", Long.MAX_VALUE);
    public static final boolean THROW_ON_MISMATCH = !"log".equalsIgnoreCase(System.getProperty("window.onMismatch"));
    /** -Dwindow.control=true: run the same queries without comparing results (the generator-only baseline). */
    public static final boolean CONTROL = Boolean.getBoolean("window.control");
    /** "Q", "QPRIME" or "" (both sides). */
    public static final String SIDE = System.getProperty("window.side", "").toUpperCase();

    static {
        Runtime.getRuntime().addShutdownHook(new Thread(() -> {
            String summary = summary();
            System.out.print(summary);
            System.out.flush();
            writeStats(summary);
        }));
        if (STATS != null) {
            Thread t = new Thread(() -> {
                while (true) {
                    try {
                        Thread.sleep(60_000);
                    } catch (InterruptedException e) {
                        return;
                    }
                    writeStats(summary());
                }
            }, "window-stats");
            t.setDaemon(true);
            t.start();
        }
    }

    private WindowStats() {
    }

    /** -Dwindow.break=R1,R2 switches soundness rules off, to measure the false alarms each prevents. */
    public static boolean broken(String rule) {
        return ("," + System.getProperty("window.break", "") + ",").contains("," + rule + ",");
    }

    public static String bucket(int rows) {
        return rows == 0 ? "0" : rows == 1 ? "1" : rows < 10 ? "2-9" : "10+";
    }

    public static void count(String key) {
        COUNTERS.computeIfAbsent(key, k -> new AtomicLong()).incrementAndGet();
    }

    /** Called once per completed comparison; ends the run when the requested number is reached. */
    public static void compared(String oracle) {
        count(oracle + " | compared");
        if (COMPARED.incrementAndGet() >= MAX_CHECKS) {
            System.exit(0);
        }
    }

    public static synchronized void finding(String oracle, String category, String detail) {
        String key = oracle + " | MISMATCH | " + category;
        long seconds = (System.currentTimeMillis() - START) / 1000;
        FIRST_SEEN.putIfAbsent(oracle + " | FIRST SEEN | " + category, seconds);
        long n = COUNTERS.computeIfAbsent(key, k -> new AtomicLong()).incrementAndGet();
        if (n > LOG_LIMIT) {
            return;
        }
        String text = "==== " + oracle + " | " + category + " | +" + seconds + "s" + System.lineSeparator() + detail
                + System.lineSeparator();
        try {
            if (LOG.getParent() != null) {
                Files.createDirectories(LOG.getParent());
            }
            Files.write(LOG, text.getBytes(StandardCharsets.UTF_8), StandardOpenOption.CREATE,
                    StandardOpenOption.APPEND);
        } catch (IOException e) {
            System.err.println("cannot write " + LOG + ": " + e.getMessage());
        }
    }

    private static String summary() {
        StringBuilder sb = new StringBuilder();
        sb.append("\n==== window oracle summary (").append((System.currentTimeMillis() - START) / 1000)
                .append(" s) ====\n");
        for (Map.Entry<String, AtomicLong> e : new TreeMap<>(COUNTERS).entrySet()) {
            sb.append(String.format("%8d  %s%n", e.getValue().get(), e.getKey()));
        }
        for (Map.Entry<String, Long> e : new TreeMap<>(FIRST_SEEN).entrySet()) {
            sb.append(String.format("%8d  %s%n", e.getValue(), e.getKey()));
        }
        return sb.toString();
    }

    private static synchronized void writeStats(String summary) {
        if (STATS == null) {
            return;
        }
        try {
            Path target = Paths.get(STATS);
            Path tmp = Paths.get(STATS + ".tmp");
            Files.write(tmp, summary.getBytes(StandardCharsets.UTF_8));
            Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException e) {
            System.err.println("cannot write " + STATS + ": " + e.getMessage());
        }
    }
}
