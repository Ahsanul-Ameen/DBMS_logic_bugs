# Bug replay: runs one oracle against an old DuckDB release and reports when it first finds the expected bug.
#
#   .\replay.ps1 -Version 1.5.5.0 -Oracle WINDOW_EQUIV -Match "PARTITION BY a, a" -Label F2_equiv
#
# -Version  a driver in engines\duckdb_jdbc\  (0.3.1, 1.1.3, 1.2.0, 1.5.5.0, 1.5.6.0)
# -Match    text that the finding's category must contain to count as "this bug"
# -Seeds    random seeds to try (time to detection is reported per seed)
# -Seconds  time limit per seed

param(
    [Parameter(Mandatory)] [string]$Version,
    [Parameter(Mandatory)] [string]$Oracle,
    [Parameter(Mandatory)] [string]$Label,
    [string]$Match = "",
    [long[]]$Seeds = @(1, 2, 3, 4, 5),
    [int]$Seconds = 60,
    [switch]$Control,
    [switch]$Dev
)

$proj = Split-Path $PSScriptRoot -Parent
$root = Split-Path $proj -Parent
$driver = Join-Path $proj "replay\engines\duckdb_jdbc\duckdb_jdbc-$Version.jar"
if (-not (Test-Path $driver)) { throw "no driver $driver" }

foreach ($seed in $Seeds) {
    $name = "replay_${Label}_seed$seed"
    $args2 = @{ Dbms = "duckdb"; Oracle = $Oracle; Label = $name; Seconds = $Seconds; Queries = 60; Seed = $seed; Driver = $driver; DbPrefix = "replay" }
    if ($Oracle -notlike "WINDOW_*") { $args2.Stop = $true }
    if ($Control) { $args2.Control = $true }
    if ($Dev) { $args2.Dev = $true }
    & (Join-Path $PSScriptRoot "run.ps1") @args2 | Out-Null
    $log = Join-Path $proj "runs\$name.findings.log"
    $txt = Get-Content (Join-Path $proj "runs\$name.txt")
    $compared = ($txt | Where-Object { $_ -match '\| compared$' }) -replace '^\s*(\d+).*', '$1'
    $exit = ($txt | Where-Object { $_ -match '^exit code' })
    $first = $null; $count = 0
    if (Test-Path $log) {
        $hits = Select-String -Path $log -Pattern '^==== ' | Where-Object { $_.Line -like "*$Match*" }
        $count = @($hits).Count
        if ($count -gt 0) { $first = ($hits[0].Line -replace '.*\| \+(\d+)s$', '$1') }
    }
    "{0,-42} DuckDB {1,-8} seed {2}: {3}" -f $Label, $Version, $seed, $(
        if ($count -gt 0) { "DETECTED, first after $first s ($count findings in $compared comparisons)" }
        else { "not detected ($compared comparisons; $exit)" })
}
