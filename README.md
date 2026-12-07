# Folding the Window

Test oracles for logic bugs in **SQL window functions** (`SUM(...) OVER (...)` and the like), built into
[SQLancer](https://github.com/sqlancer/sqlancer) for SQLite, PostgreSQL and DuckDB.

## Results

A 24-hour campaign on the development versions of SQLite, PostgreSQL and DuckDB (5 oracles × 5 seeds × 3
engines, October 2026; 1,910 run-hours with the control and baselines):

- **1.28 billion comparisons.** All mismatches but 8 in DuckDB were traced to an engine behaviour; those 8 could not be
  reproduced.
- **No false alarms in the checks:** 0 in the gates, and 0 mismatches in a control of 53.5 million comparisons
  with nothing compared.
- **One DuckDB bug not reported before:** a `RANGE … 0 PRECEDING` frame sometimes splits tied rows, so the same
  query gives different answers. Seen in release 1.5.5 on Windows (75 of 1,000 runs) and in the development
  version of 23 October on Linux (25 of 1,000). Release 2.0.0 and the development version of 30 October no
  longer show it, so it was not filed.
- **One PostgreSQL regression, found independently:** `to_char(1, '9.')` returned a zero byte on master
  (#19771; reported by someone else on 18 October, fixed on 20 October).
- **One SQLite bug not reported before, found by the Python prototype** (`whole_partition_oracle/`): in a
  query with two differently defined windows, a window result compared with a text column is compared with
  `BINARY` instead of the column's collation. Reproduces on 3.43.2, 3.45.3, 3.53.3 and trunk 3.55.0; not posted
  yet (draft in `whole_partition_oracle/results/sqlite_bug_report_draft.md`).
- **Known behaviours found again:** DuckDB's −0.0 sign loss (#25417), filters pushed below a window in all three
  engines, and three old DuckDB window bugs, each re-found within 9 seconds in at least two of three seeds.
- **Limits:** two bugs not reported before (DuckDB and SQLite), against 45 for CODDTest and 66 for EET in their
  papers; two DuckDB findings could not be reproduced; none of the baselines' 9 reports is a confirmed bug
  (6 false alarms, 1 internal error, 2 not classifiable; `folding_the_window/results/baseline_classification.md`).

Full results and the answers to the research questions: [`folding_the_window/REPORT.md`](folding_the_window/REPORT.md).

## The oracles

| Oracle | `--oracle` | What it compares |
|---|---|---|
| Folding | `WINDOW_FOLD` | the query against a copy in which the window value, computed by a helper query, is a literal (CODDTest's constant folding, made sound for windows) |
| Equivalences | `WINDOW_EQUIV` | partition and frame rewrites that must give the same value |
| Peer groups | `WINDOW_PEER` | rows that tie on the `ORDER BY` key |
| Fence | `WINDOW_FENCE` | the window with and without a filter that an engine may push below it |
| Self-join | `WINDOW_SELFJOIN` | the window value against the same value computed by a self-join |

The soundness rules are in `folding_the_window/G1_soundness_rules.md`, the results in
`folding_the_window/results/`, and the findings in `folding_the_window/investigations/FINDINGS.md`.

## What is in the repository

```
sqlancer_changes/             the oracles: 22 new or changed SQLancer files + BASE_COMMIT.txt (d8e6b158)
folding_the_window/
  linux/                      Linux scripts: build, run, campaign, PostgreSQL servers, replay, coverage, EET
    engines/                  build the development versions of SQLite, PostgreSQL, DuckDB and EET
  windows/                    Windows (PowerShell) scripts: build, run, campaigns, replay, coverage
    engines/                  build SQLite trunk on Windows (Git Bash)
  aggregate.py, aggregate24.py, eet_summary.py, coverage/*.py   tables in results/, used by both
  G1_soundness_rules.md       the 12 soundness rules
  results/                    the result tables
  investigations/             the findings and their reproducers
  replay/                     the known-bug corpus
  runs/, runs24/              raw counters (*.stats.txt) and logged mismatches (*.findings.log)
whole_partition_oracle/       the Python prototype of folding for the four window classes on SQLite
evaluation_extra/             comparison overhead (throughput) and the baseline report classification
reports/                      the Phase 1-4 course reports
```

Both platforms write their runs to the same `runs/` and `runs24/` and their tables to the same `results/`.

## Choose a setup

| | Linux laptop or workstation (also WSL2) | Linux server without root | Windows laptop |
|---|---|---|---|
| Scripts | `*.sh` | `*.sh` | `*.ps1` (PowerShell) |
| JDK 21, Maven 3.9, git | package manager | unpacked in your home directory | installers |
| Settings | `local.env` | `local.env`, or the defaults (made for csa-grads) | parameters of the scripts |
| Quick start (released engines) | yes, about 10 minutes | yes | yes |
| Development engines, full campaign | yes | yes (how the paper's results were made) | SQLite and DuckDB; PostgreSQL as installed |

macOS is not supported (the scripts use `/proc`, `ps -L` and `setsid`).

## Linux: quick start on released engines

No engine has to be built: SQLite 3.49.1 and DuckDB 1.3.0 come with SQLancer's JDBC drivers, and PostgreSQL
is a server you install.

```sh
git clone <this repository> folding_the_window_linux
cd folding_the_window_linux/folding_the_window/linux
cp local.env.example local.env        # then edit it: FTW_ROOT (a local disk), MAXPROC
./build.sh --freeze                    # clones SQLancer at the base commit, applies the changes, builds (about 1 min)

# the gate: 3,000 folding comparisons per engine; "MISMATCH" must not appear in the .stats.txt file
./run.sh --dbms sqlite3 --oracle WINDOW_FOLD --checks 3000 --seed 2026 --queries 60 --bundled --label gate_sqlite
./run.sh --dbms duckdb  --oracle WINDOW_FOLD --checks 3000 --seed 2026 --queries 60 --bundled --label gate_duckdb
```

Output goes to `$FTW_ROOT/runs/<label>.txt`, `.stats.txt` (counters) and `.findings.log` (the queries of every
mismatch). Other oracles: `--oracle WINDOW_EQUIV` (or `_PEER`, `_FENCE`, `_SELFJOIN`) with `--seconds 600`.

**PostgreSQL** (Ubuntu or Debian; other distributions alike):

```sh
sudo apt install postgresql
sudo -u postgres psql -c "ALTER USER postgres PASSWORD 'postgres'"
sudo -u postgres createdb test
./run.sh --dbms postgres --oracle WINDOW_FOLD --checks 3000 --seed 2026 --queries 60 --port 5432 --label gate_postgres
```

**A campaign on released engines.** With `RUN_EXTRA="--bundled"` and `PG_EXTERNAL=1` in `local.env` (as in
`local.env.example`), the scheduler runs on these engines. `plans24.conf` is the paper's campaign (1,910
run-hours); for a shorter one, copy it, lower the hours (fractions such as `0.5` work), and point `PLANS24` at
the copy:

```sh
cp plans24.conf plans_short.conf      # edit: e.g. hours 1 instead of 24 in the c24 line
PLANS24=$PWD/plans_short.conf ./campaign24.sh start
PLANS24=$PWD/plans_short.conf ./campaign24.sh status
./campaign24.sh stop                  # progress is kept; start resumes
PLANS24=$PWD/plans_short.conf ./sync_results.sh   # counters into ../runs24/, tables into ../results/campaign24_<prefix>.md
```

On the bundled DuckDB 1.3.0 expect mismatches within seconds: the self-join oracle finds DuckDB's negative
`COUNT(*)` over a reversed `ROWS` frame (#23589, fixed in July 2026), a known bug of that release.

The scheduler also runs `sync_results.sh` every 30 minutes and when it ends; the tables come from the
counters in `runs24/` (`aggregate24.py <prefix>` rebuilds one table).

## Linux: the paper's setup (development engines)

The paper's results were made on csa-grads (RHEL 9.8, 48 hardware threads, no root) with the development
versions of the three engines:

| Engine | Version in the campaign | Built by |
|---|---|---|
| SQLite | 3.54.0 trunk `252c0b7bf5a727d2` (2026-10-04) | `linux/engines/build_sqlite_dev.sh` |
| PostgreSQL | 20devel master `03985e1e52672c70297b38a3c658fefb6faa57cf` (2026-10-05) | `linux/engines/build_postgres_dev.sh` |
| DuckDB | main `fc2df0ff53e41a56a7327c130cd20fedc6e39f94` (2026-10-04), via duckdb-java | `linux/engines/build_duckdb_dev.sh` |

The build scripts take the **newest** trunk, master and main. To rebuild exactly these versions, check out
the commits above in the scripts' source folders (`$FTW_ROOT/engines/src/`) before building. The DuckDB
driver does not compile against DuckDB main after 14 October 2026 (see the head of `linux/engines/build_duckdb_dev.sh`).

Requirements beyond the quick start: gcc and make, cmake and ninja (`pip install --user cmake ninja` works
without root), Python 3, perl, curl. Then, in `folding_the_window/linux/`:

```sh
bash engines/build_sqlite_dev.sh                 # $FTW_ROOT/engines/sqlite, sqlite-cov
bash engines/build_postgres_dev.sh 8             # $FTW_ROOT/engines/pg-dev, pg-cov (builds ICU first)
bash engines/build_duckdb_dev.sh 8               # $FTW_ROOT/engines/jdbc/duckdb_jdbc-dev.jar
./pg.sh start dev                                # PostgreSQL master on port 54320, database "test"
```

Remove `RUN_EXTRA` and `PG_EXTERNAL` from `local.env`. Then the gates are the commands above without
`--bundled` and `--port`, and the campaign is `./campaign24.sh start`. Further parts of the evaluation:

```sh
./replay.sh all                        # known DuckDB bugs on old releases -> ../results/replay_linux.md
./coverage.sh sqlite                   # -> ../results/coverage_sqlite_linux.md (also: postgres)
bash engines/build_eet.sh 4 && ./eet_baseline.sh all    # -> ../results/eet_baseline.md
```

**Time.** The full plan is 1,910 run-hours. DuckDB runs are limited to `MAX_DUCKDB` at a time (each starts a
thread pool as large as the machine), and the 600 DuckDB campaign hours dominate: with 3 at a time that is
about 8 days, with 1 at a time 25 days. A laptop that sleeps pauses the runs; `campaign24.sh start` resumes
after a reboot.

**On a shared server without root**, the defaults in `env.sh` are what csa-grads needed:

- JDK and Maven unpacked in `~/db_research_tools/` (`jdk-21.0.12.1+1/`, `apache-maven-3.9.9/`); everything
  else on the local disk under `/var/tmp/$USER/ftw`, not in the network home directory.
- At most 16 runs at a time, all under `nice -n 10`.
- A thread budget: csa-grads locks an account out of new logins above 1,000 threads, so the scheduler starts
  nothing above 850 and stops the newest run above 900.
- Long jobs are started in a scope of the user's systemd manager, with lingering on
  (`loginctl enable-linger`), so that they survive the end of the SSH session.
- Nothing restarts after a reboot of the server: check, then `./campaign24.sh start`.
- `/var/tmp` is cleaned by age, so `sync_results.sh` copies the small result files to the project folder.

The comments at the head of `linux/env.sh`, `run.sh` and `campaign24.sh` explain why each of these is there.

## Windows laptop

The scripts are in `folding_the_window\windows\`. `build.ps1 -Setup` creates `sqlancer\` at the top of the
repository, next to `sqlancer_changes\`; a Maven copy in `tools\apache-maven-3.9.9\` there is used if present,
otherwise `mvn` on PATH.

Install git, a JDK 21 and Maven, and for PostgreSQL the installer from postgresql.org (user `postgres`,
password `postgres`, port 5432); then create an empty database `test`, in pgAdmin or with
`"C:\Program Files\PostgreSQL\<version>\bin\createdb.exe" -U postgres test`. In PowerShell, from
`folding_the_window\windows\`:

```powershell
.\build.ps1 -Setup -Freeze             # clone SQLancer at the base commit, apply the changes, build, freeze to ..\dist\
.\run.ps1 -Dbms sqlite3  -Oracle WINDOW_FOLD -Checks 3000 -Seed 2026 -Queries 60 -Label gate_sqlite
.\run.ps1 -Dbms duckdb   -Oracle WINDOW_FOLD -Checks 3000 -Seed 2026 -Queries 60 -Label gate_duckdb
.\run.ps1 -Dbms postgres -Oracle WINDOW_FOLD -Checks 3000 -Seed 2026 -Queries 60 -Label gate_postgres
.\campaign.ps1 -Dbms duckdb -Seconds 60    # short campaign: 5 oracles x 5 seeds x 60 s
python ..\aggregate.py                     # ..\results\campaign.md
```

Without further drivers these run on the engines SQLancer bundles. For other releases put the JDBC jars from
Maven Central into `folding_the_window\replay\engines\sqlite_jdbc\` and `...\duckdb_jdbc\` (`org.xerial:sqlite-jdbc`,
`org.duckdb:duckdb_jdbc`). `campaign24.ps1` (the 24-hour campaign) also needs SQLite trunk built as
`windows\engines\sqlite\sqlitejdbc.dll` by `windows\engines\build_sqlite_dev.sh` (Git Bash with a portable MinGW GCC).
The Windows scripts were moved into `windows\` and adapted on 29 October 2026 without a Windows machine; they
have not been run since.

## Reproducing the findings

| Finding | Reproducer |
|---|---|
| DuckDB: `RANGE ... 0 PRECEDING` splits peers intermittently (not filed; not seen in 2.0.0 or main of 30 October) | `investigations/duckdb_range0_report.md` (a shell loop with the DuckDB CLI); fails on 1.5.5 on Windows with `EXCLUDE TIES` |
| PostgreSQL master: `to_char(1, '9.')` returns a zero byte (bug #19771, fixed 2026-10-20) | `investigations/postgres_to_char_zero_byte.sql` (psql) |
| DuckDB `EXCLUDE TIES` variant of the first | `investigations/duckdb_exclude_ties_minimal.sql` |
| SQLite: with two differently defined windows, a window result is compared with a text column under `BINARY` instead of the column's collation (not posted yet) | `whole_partition_oracle/results/repro_two_windows_collation.sql` (sqlite3 shell) |

## Licence

SQLancer is MIT-licensed; the files in `sqlancer_changes/` are modified or new SQLancer source files and fall
under its licence. A licence for the rest of this repository has not been chosen yet.
