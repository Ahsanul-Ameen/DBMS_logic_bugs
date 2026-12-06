# Coverage of the SQLite code that differs between Q and Q', measured with gcov.
#
#   .\coverage.ps1                      all five oracles, 2,000 comparisons each
#   python coverage_diff.py             the table (results\coverage_sqlite.md)
#
# Every oracle runs three times with the same seed (same databases and queries) on the instrumented SQLite:
#   NONE    database generation and helper queries only
#   Q       the same plus the original query of every comparison
#   QPRIME  the same plus the transformed query of every comparison
# The lines executed in each run are saved in lines\<oracle>_<side>.txt.

param(
    [string[]]$Oracles = @("WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"),
    [int]$Checks = 2000,
    [long]$Seed = 42
)

$proj = Split-Path $PSScriptRoot -Parent
$cov = Join-Path $env:USERPROFILE "db_research_tools\sqlite-cov"
$gcov = Join-Path $env:USERPROFILE "db_research_tools\mingw64\bin\gcov.exe"
$driver = (Get-ChildItem (Join-Path $proj "replay\engines\sqlite_jdbc") -Filter *.jar | Select-Object -Last 1).FullName
$lines = Join-Path $proj "coverage\lines"
New-Item -ItemType Directory -Force $lines | Out-Null

foreach ($o in $Oracles) {
    foreach ($side in "NONE", "Q", "QPRIME") {
        Get-ChildItem $cov -Filter *.gcda | ForEach-Object { [IO.File]::Delete($_.FullName) }
        & (Join-Path $PSScriptRoot "run.ps1") -Dbms sqlite3 -Oracle $o -Side $side -Checks $Checks -Seconds 900 -Queries 100 `
            -Seed $Seed -Label "coverage_${o}_$side" -Driver $driver -SqliteLib $cov `
            -WorkDir (Join-Path $proj "coverage\work") -OutDir (Join-Path $proj "coverage\runs") -Quiet
        if (-not (Test-Path (Join-Path $cov "sqlite3.gcda"))) { "no coverage data for $o $side"; continue }
        Push-Location $cov
        & $gcov sqlite3.gcda 2>&1 | Out-Null
        Pop-Location
        # keep "line number" of every executed line, and the total of executable lines
        $exec = 0; $hit = New-Object System.Collections.Generic.List[string]
        foreach ($l in [IO.File]::ReadLines((Join-Path $cov "sqlite3.c.gcov"))) {
            $c = $l.IndexOf(':'); if ($c -lt 0) { continue }
            $count = $l.Substring(0, $c).Trim()
            if ($count -eq '-') { continue }
            $exec++
            if ($count -ne '#####' -and $count -ne '=====') {
                $c2 = $l.IndexOf(':', $c + 1); $hit.Add($l.Substring($c + 1, $c2 - $c - 1).Trim())
            }
        }
        [IO.File]::WriteAllLines((Join-Path $lines "${o}_$side.txt"), $hit)
        "{0,-16} {1,-7} executed {2,6} of {3} executable lines" -f $o, $side, $hit.Count, $exec
    }
}
