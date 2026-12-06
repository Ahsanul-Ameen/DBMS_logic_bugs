# Prints one line per run in runs\: comparisons, mismatches by category, time.
#   .\summarize.ps1              all runs
#   .\summarize.ps1 G2_*         runs whose label matches

param([string]$Filter = "*")

Get-ChildItem (Join-Path (Split-Path $PSScriptRoot -Parent) "runs") -Filter "$Filter.txt" | Sort-Object Name | ForEach-Object {
    $lines = Get-Content $_.FullName
    $compared = ($lines | Where-Object { $_ -match '^\s*(\d+)\s+.*\| compared$' } |
        ForEach-Object { [int]($_ -replace '^\s*(\d+).*', '$1') } | Measure-Object -Sum).Sum
    $mism = $lines | Where-Object { $_ -match '\| MISMATCH \|' }
    $total = ($mism | ForEach-Object { [int]($_ -replace '^\s*(\d+).*', '$1') } | Measure-Object -Sum).Sum
    $time = ($lines | Where-Object { $_ -match '^exit code' }) -replace '^exit code -?\d+, ', ''
    "{0,-34} compared {1,6}   mismatches {2,5}   {3}" -f $_.BaseName, $compared, [int]$total, $time
    $mism | ForEach-Object { "      " + ($_ -replace '^\s*(\d+)\s+.*?\| MISMATCH \| ', '$1  ') }
}
