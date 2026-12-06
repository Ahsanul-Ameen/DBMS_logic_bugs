# Builds SQLancer (with the window oracles) into sqlancer\target\sqlancer-2.0.0.jar at the top of the repository
#
#   .\build.ps1            compile and package, tests skipped
#   .\build.ps1 -Freeze    also copy the jar and its libraries to folding_the_window\dist\, which run.ps1 uses
#   .\build.ps1 -Setup     first set up sqlancer\: clone upstream SQLancer at the commit in
#                          sqlancer_changes\BASE_COMMIT.txt if it is missing, then copy every file of
#                          sqlancer_changes\src over it (overwrites those files in an existing sqlancer\)
#
# Needs git and a JDK 21 on PATH. Maven is the copy in tools\ if it is there, otherwise mvn on PATH.
# -Freeze keeps an existing dist\ as dist_<date>\ (an earlier build can still be rerun exactly).

param([switch]$Freeze, [switch]$Setup)

$proj = Split-Path $PSScriptRoot -Parent
$root = Split-Path $proj -Parent
$sqlancer = Join-Path $root "sqlancer"
$changes = Join-Path $root "sqlancer_changes"
if ($Setup) {
    if (-not (Test-Path (Join-Path $sqlancer ".git"))) {
        $base = (Get-Content (Join-Path $changes "BASE_COMMIT.txt") -Raw).Trim()
        git clone -q https://github.com/sqlancer/sqlancer.git $sqlancer
        git -C $sqlancer checkout -q $base
    }
    # robocopy exit codes below 8 mean success
    robocopy (Join-Path $changes "src") (Join-Path $sqlancer "src") /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "copying sqlancer_changes failed (robocopy $LASTEXITCODE)" }
    "applied sqlancer_changes to $sqlancer"
}
$mvn = Join-Path $root "tools\apache-maven-3.9.9\bin\mvn.cmd"
if (-not (Test-Path $mvn)) { $mvn = "mvn" }
Push-Location $sqlancer
try {
    & $mvn -B -q package -DskipTests 2>&1 | ForEach-Object { "$_" } |
        Where-Object { $_ -notmatch '^WARNING: |RemoteException' }
    $code = $LASTEXITCODE
    "BUILD EXIT=$code"
} finally {
    Pop-Location
}
if ($Freeze -and $code -eq 0) {
    $dist = Join-Path $proj "dist"
    if (Test-Path $dist) {
        $old = "dist_" + (Get-Date -Format "yyyyMMdd_HHmmss")
        Rename-Item $dist $old
        "kept the previous frozen build as $old"
    }
    New-Item -ItemType Directory -Force $dist | Out-Null
    Copy-Item (Join-Path $sqlancer "target\sqlancer-2.0.0.jar") $dist
    Copy-Item (Join-Path $sqlancer "target\lib") $dist -Recurse
    "frozen to $dist"
}
