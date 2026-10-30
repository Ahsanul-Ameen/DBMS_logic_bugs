# Short campaign for one engine: every window oracle x every seed, each for -Seconds seconds.
#
#   .\campaign.ps1 -Dbms sqlite3            5 oracles x 5 seeds x 60 s  (about 25 minutes)
#   .\campaign.ps1 -Dbms postgres -Seconds 86400      the 24-hour campaign of the proposal
#
# Engines: SQLite and DuckDB run on the newest released JDBC driver in replay\engines\ if present,
# PostgreSQL on the local server.

param(
    [Parameter(Mandatory)] [ValidateSet("sqlite3", "postgres", "duckdb")] [string]$Dbms,
    [string[]]$Oracles = @("WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"),
    [long[]]$Seeds = @(1, 2, 3, 4, 5),
    [int]$Seconds = 60,
    [string]$Prefix = "campaign",
    [switch]$Control
)

$driver = ""
$dir = Join-Path (Split-Path $PSScriptRoot -Parent) ("replay\engines\" + $(if ($Dbms -eq "sqlite3") { "sqlite_jdbc" } else { "duckdb_jdbc" }))
if ($Dbms -ne "postgres" -and (Test-Path $dir)) {
    $newest = Get-ChildItem $dir -Filter *.jar |
        Sort-Object { [version](($_.BaseName -replace '^.*-', '')) } | Select-Object -Last 1
    if ($newest) { $driver = $newest.FullName }
}
foreach ($o in $Oracles) {
    foreach ($s in $Seeds) {
        $a = @{ Dbms = $Dbms; Oracle = $o; Seconds = $Seconds; Queries = 60; Seed = $s; Label = "${Prefix}_${Dbms}_${o}_seed$s" }
        if ($driver) { $a.Driver = $driver }
        if ($Control) { $a.Control = $true }
        & (Join-Path $PSScriptRoot "run.ps1") @a | Out-Null
    }
}
& (Join-Path $PSScriptRoot "summarize.ps1") "${Prefix}_${Dbms}_*"
