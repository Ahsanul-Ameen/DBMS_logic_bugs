# Runs one SQLancer oracle and saves its output in runs\<Label>.txt (findings in runs\<Label>.findings.log)
#
#   .\run.ps1 -Dbms sqlite3  -Oracle WINDOW_FOLD -Checks 3000 -Label G2_gate_sqlite
#   .\run.ps1 -Dbms postgres -Oracle WINDOW_FOLD -Checks 3000 -Label G3_gate_postgres
#   .\run.ps1 -Dbms sqlite3  -Oracle WINDOW_FOLD -Checks 3000 -Break R1 -Label R1_off     (rule validation)
#   .\run.ps1 -Dbms sqlite3  -Oracle WINDOW_FENCE -Seconds 3600 -Seed 1 -Label campaign   (time-boxed campaign)
#
# -Checks   stop after this many completed comparisons (0 = no limit, stop on -Seconds)
# -Seconds  time limit
# -Queries  comparisons attempted per generated database before a new database is generated
# -Break    comma-separated soundness rules to switch off (rule validation only)
# -Stop     stop at the first mismatch, the SQLancer default behaviour (otherwise mismatches are logged)
# -Control  run the same queries without comparing results (generator-only baseline)
# -Dev      use the latest build in sqlancer\target instead of the frozen copy in dist\
# -SqliteLib folder with a self-built sqlitejdbc.dll (SQLite trunk: windows\engines\sqlite)
# -Side     Q | QPRIME | NONE: run only one side of every comparison (coverage measurement)
# -WorkDir  working directory of the run (needed when several runs are active at once)
# -Driver   a JDBC driver jar that replaces the bundled one (another engine release, e.g. for bug replay)
# PostgreSQL needs a running server with user postgres / password in $env:PGPASSWORD (default "postgres")
# and an empty database called "test".

param(
    [Parameter(Mandatory)] [ValidateSet("sqlite3", "postgres", "duckdb")] [string]$Dbms,
    [Parameter(Mandatory)] [string]$Oracle,
    [Parameter(Mandatory)] [string]$Label,
    [int]$Checks = 0,
    [int]$Seconds = 600,
    [int]$Queries = 100,
    [long]$Seed = -1,
    [string]$Break = "",
    [string]$Jar = "",
    [string]$Driver = "",
    [string]$DbPrefix = "",
    [string]$SqliteLib = "",
    [string]$Side = "",
    [string]$WorkDir = "",
    [string]$OutDir = "",
    [switch]$Quiet,
    [string[]]$JvmArgs = @(),
    [string[]]$Extra = @(),
    [switch]$Stop,
    [switch]$Control,
    [switch]$Dev
)

$proj = Split-Path $PSScriptRoot -Parent
$root = Split-Path $proj -Parent
# the frozen build in dist\ (build.ps1 -Freeze), so that a rebuild does not affect long runs
$dist = Join-Path $proj "dist"
$target = if (-not $Dev -and (Test-Path (Join-Path $dist "sqlancer-2.0.0.jar"))) { $dist } else { Join-Path $root "sqlancer\target" }
$runs = if ($OutDir) { $OutDir } else { Join-Path $proj "runs" }
New-Item -ItemType Directory -Force $runs | Out-Null
$out = Join-Path $runs "$Label.txt"
$findings = Join-Path $runs "$Label.findings.log"
Remove-Item $out, $findings -ErrorAction SilentlyContinue

$stats = Join-Path $runs "$Label.stats.txt"
$jvm = @("-Dwindow.log=$findings", "-Dwindow.stats=$stats") + $JvmArgs
if ($SqliteLib) {
    # a self-built SQLite instead of the one in the driver
    $jvm += @("-Dorg.sqlite.lib.path=$((Resolve-Path $SqliteLib).Path)", "-Dorg.sqlite.lib.name=sqlitejdbc.dll")
}
if ($Side) { $jvm += "-Dwindow.side=$Side" }
if ($WorkDir) { New-Item -ItemType Directory -Force $WorkDir | Out-Null }
if (-not $Stop) { $jvm += "-Dwindow.onMismatch=log" }
if ($Checks -gt 0) { $jvm += "-Dwindow.maxChecks=$Checks" }
if ($Break) { $jvm += "-Dwindow.break=$Break" }
if ($Control) { $jvm += "-Dwindow.control=true" }

$main = @("--num-threads", "1", "--timeout-seconds", "$Seconds", "--num-queries", "$Queries",
          "--print-progress-information", "false")
if ($Seed -ge 0) { $main += @("--random-seed", "$Seed") }
# two runs on the same engine at the same time need different database names
if ($DbPrefix) { $main += @("--database-prefix", $DbPrefix) }
if ($Dbms -eq "postgres") {
    $pw = if ($env:PGPASSWORD) { $env:PGPASSWORD } else { "postgres" }
    $main += @("--username", "postgres", "--password", $pw)
}
if ($Driver) {
    # the chosen driver first on the class path, so it wins over the bundled one
    $Jar = (Resolve-Path $Driver).Path + ";" + (Join-Path $target "sqlancer-2.0.0.jar")
}
$cp = if ($Jar) { @("-cp", $Jar, "sqlancer.Main") } else { @("-jar", (Join-Path $target "sqlancer-2.0.0.jar")) }

# SQLancer writes databases\ and logs\ into the current directory, so parallel runs need their own -WorkDir
Push-Location $(if ($WorkDir) { $WorkDir } else { $target })
try {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & java @jvm @cp @main $Dbms --oracle $Oracle @Extra 2>&1 | ForEach-Object { "$_" } |
        Where-Object { $_ -notmatch '^WARNING: |^SLF4J|RemoteException|^\[INFO\]' } |
        Out-File -Encoding utf8 $out
    "exit code $LASTEXITCODE, $([int]$sw.Elapsed.TotalSeconds) s" | Out-File -Encoding utf8 -Append $out
} finally {
    Pop-Location
}
if (-not $Quiet) { Get-Content $out | Select-Object -Last 45 }
