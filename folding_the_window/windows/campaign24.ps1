# The campaign: every oracle x every seed, 24 hours each, several runs in parallel; runs detached, keeps the
# computer awake, and resumes after a reboot.
#
#   .\campaign24.ps1 -Start -Engines sqlite3                 start (or resume) in the background
#   .\campaign24.ps1 -Start -Engines sqlite3,postgres,duckdb
#   .\campaign24.ps1 -Status                                 what is done, running and waiting
#   .\campaign24.ps1 -Stop                                   stop everything now (progress is kept)
#
# Other plans run beside the campaign under their own -Prefix (give it to -Status too):
#   .\campaign24.ps1 -Start -Prefix b24 -Oracles NoREC,QUERY_PARTITIONING,CODDTest -Hours 1 -Parallel 1   baselines
#   .\campaign24.ps1 -Start -Prefix k24 -Control -Hours 1 -Parallel 1          the same queries, nothing compared
#   python aggregate24.py                                    tables from what has run so far
#
# A run that ends early is restarted with a new seed (a "segment") until its hours are used. Output: runs24\.
#
# Engines: sqlite3  = SQLite development trunk built by windows\engines\build_sqlite_dev.sh
#          postgres = the server at localhost:$PgPort (user postgres, password $env:PGPASSWORD or "postgres")
#          duckdb   = the newest driver in replay\engines\duckdb_jdbc

param(
    [switch]$Start, [switch]$Status, [switch]$Stop,
    [string[]]$Engines = @("sqlite3"),
    [string[]]$Oracles = @("WINDOW_FOLD", "WINDOW_EQUIV", "WINDOW_PEER", "WINDOW_FENCE", "WINDOW_SELFJOIN"),
    [string[]]$Seeds = @("1", "2", "3", "4", "5"),
    [double]$Hours = 24,
    [int]$Parallel = 8,
    [int]$PgPort = 5432,
    [string]$Prefix = "c24",
    [switch]$Control,
    # internal: the detached scheduler and one worker per run
    [switch]$Scheduler, [string]$Job = ""
)

$ErrorActionPreference = "Continue"
# a list given on a "powershell -File" command line arrives as one comma-separated string
$Engines = @($Engines | ForEach-Object { $_ -split ',' })
$Oracles = @($Oracles | ForEach-Object { $_ -split ',' })
$Seeds = @($Seeds | ForEach-Object { $_ -split ',' })
$proj = Split-Path $PSScriptRoot -Parent
$out = Join-Path $proj "runs24"
New-Item -ItemType Directory -Force $out | Out-Null
$stopFile = Join-Path $out "STOP"
$total = [int]($Hours * 3600)

function Get-Jobs {
    foreach ($s in $Seeds) { foreach ($o in $Oracles) { foreach ($e in $Engines) { "${Prefix}_${e}_${o}_seed$s" } } }
}
# seconds used so far: finished segments, plus the stats file of an unfinished one
function Get-Elapsed($job) {
    $done = 0; $known = @{}
    $state = Join-Path $out "$job.state.csv"
    if (Test-Path $state) {
        Get-Content $state | ForEach-Object { $p = $_ -split ','; if ($p.Count -ge 3) { $done += [int]$p[2]; $known[$p[0]] = $true } }
    }
    Get-ChildItem $out -Filter "${job}_seg*.stats.txt" -ErrorAction SilentlyContinue | ForEach-Object {
        $seg = ($_.BaseName -replace '^.*_seg(\d+)\.stats$', '$1')
        if (-not $known.ContainsKey($seg)) {
            $h = Get-Content $_.FullName -TotalCount 3 | Where-Object { $_ -match 'summary \((\d+) s\)' }
            if ($h) { $done += [int]($h -replace '.*summary \((\d+) s\).*', '$1') }
        }
    }
    $done
}
function Get-RunningJobs {
    Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
        Where-Object { $_.CommandLine -match 'campaign24\.ps1' -and $_.CommandLine -match '-Job ' } |
        ForEach-Object { if ($_.CommandLine -match '-Job\s+"?([\w]+)') { $Matches[1] } } |
        Where-Object { $_ -like "${Prefix}_*" }
}
# several plans (campaign, baselines, control) can run side by side; each has its own -Prefix
function Get-Scheduler {
    Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object {
        $_.CommandLine -match 'campaign24\.ps1' -and $_.CommandLine -match '-Scheduler' -and $_.CommandLine -match "-Prefix $Prefix(\s|$)" }
}

# ------------------------------------------------------------------ one run (worker)
if ($Job) {
    $m = [regex]::Match($Job, "^${Prefix}_(sqlite3|postgres|duckdb)_(\w+)_seed(\d+)$")
    $dbms = $m.Groups[1].Value; $oracle = $m.Groups[2].Value; $seed = [int]$m.Groups[3].Value
    $state = Join-Path $out "$Job.state.csv"
    $seg = @(Get-ChildItem $out -Filter "${Job}_seg*.txt" | Where-Object { $_.Name -notmatch 'stats|findings' }).Count
    while (-not (Test-Path $stopFile)) {
        $used = Get-Elapsed $Job
        $left = $total - $used
        if ($left -lt 60) { break }
        $seg++
        $a = @{ Dbms = $dbms; Oracle = $oracle; Seconds = $left; Queries = 100; Seed = ($seed * 1000 + $seg)
                Label = "${Job}_seg$seg"; OutDir = $out; WorkDir = (Join-Path $out "work\$Job"); Quiet = $true
                JvmArgs = @("-Xmx1g", "-Dwindow.logLimit=50") }
        if ($Control) { $a.Control = $true }
        if ($dbms -eq "sqlite3") {
            $a.Driver = (Get-ChildItem (Join-Path $proj "replay\engines\sqlite_jdbc") -Filter *.jar | Select-Object -Last 1).FullName
            $a.SqliteLib = Join-Path $PSScriptRoot "engines\sqlite"
        } elseif ($dbms -eq "duckdb") {
            $dev = Join-Path $PSScriptRoot "engines\duckdb_jdbc-dev.jar"
            $a.Driver = if (Test-Path $dev) { $dev } else {
                (Get-ChildItem (Join-Path $proj "replay\engines\duckdb_jdbc") -Filter *.jar |
                    Sort-Object { [version](($_.BaseName -replace '^.*-', '')) } | Select-Object -Last 1).FullName }
        } else {
            $a.DbPrefix = "w" + ([Math]::Abs($Job.GetHashCode()) % 100000) + "x"
            $a.Extra = @("--connection-url", "postgresql://localhost:$PgPort/test")
        }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        & (Join-Path $PSScriptRoot "run.ps1") @a
        $secs = [int]$sw.Elapsed.TotalSeconds
        Add-Content $state "$seg,$used,$secs"
        if ($secs -lt 20) { Start-Sleep -Seconds 20 }   # an engine that fails at once must not spin
    }
    exit 0
}

# ------------------------------------------------------------------ scheduler (detached)
if ($Scheduler) {
    Add-Type -Namespace Win32 -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);'
    $self = $MyInvocation.MyCommand.Path
    while (-not (Test-Path $stopFile)) {
        [Win32.Power]::SetThreadExecutionState([uint32]"0x80000001") | Out-Null   # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
        $running = @(Get-RunningJobs)
        $waiting = @(Get-Jobs | Where-Object { $running -notcontains $_ -and ((Get-Elapsed $_) -lt ($total - 60)) })
        if ($waiting.Count -eq 0 -and $running.Count -eq 0) { break }
        $free = $Parallel - $running.Count
        foreach ($j in ($waiting | Select-Object -First ([Math]::Max($free, 0)))) {
            $args2 = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$self`"", "-Job", $j, "-Hours", $Hours,
                       "-Prefix", $Prefix, "-PgPort", $PgPort)
            if ($Control) { $args2 += "-Control" }
            Start-Process powershell.exe -ArgumentList $args2 -WindowStyle Hidden
            Start-Sleep -Seconds 3
        }
        Add-Content (Join-Path $out "scheduler.log") ("{0}  running {1}  waiting {2}" -f (Get-Date -Format s), $running.Count, $waiting.Count)
        Start-Sleep -Seconds 60
    }
    Add-Content (Join-Path $out "scheduler.log") ("{0}  scheduler ends" -f (Get-Date -Format s))
    exit 0
}

# ------------------------------------------------------------------ commands
if ($Stop) {
    Set-Content $stopFile "stopped $(Get-Date -Format s)"
    Get-CimInstance Win32_Process | Where-Object {
        ($_.Name -eq 'java.exe' -and $_.CommandLine -match 'runs24') -or
        ($_.Name -eq 'powershell.exe' -and $_.CommandLine -match 'campaign24\.ps1' -and $_.CommandLine -match '-Job |-Scheduler')
    } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    "stopped. Progress is kept; -Start resumes."
    return
}
if ($Start) {
    Remove-Item $stopFile -ErrorAction SilentlyContinue
    $already = Get-Scheduler
    if ($already) { "a scheduler is already running (process $($already.ProcessId)); use -Stop first to change the plan"; return }
    $args2 = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$($MyInvocation.MyCommand.Path)`"", "-Scheduler",
               "-Engines", ($Engines -join ','), "-Oracles", ($Oracles -join ','), "-Seeds", ($Seeds -join ','),
               "-Hours", $Hours, "-Parallel", $Parallel, "-PgPort", $PgPort, "-Prefix", $Prefix)
    if ($Control) { $args2 += "-Control" }
    Start-Process powershell.exe -ArgumentList $args2 -WindowStyle Hidden
    $n = @(Get-Jobs).Count
    "started: $n runs of $Hours h, $Parallel at a time, about {0:N1} days in total. Output: $out" -f ($n * $Hours / $Parallel / 24)
    return
}
# -Status (default)
$running = @(Get-RunningJobs)
$rows = Get-ChildItem $out -Filter "${Prefix}_*.state.csv" -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName -replace '\.state$', '' }
$all = @($rows) + @($running) + @(Get-ChildItem $out -Filter "${Prefix}_*_seg1.txt" -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName -replace '_seg1$', '' }) | Sort-Object -Unique
foreach ($j in $all) {
    $e = Get-Elapsed $j
    "{0,-46} {1,6:N1} h used   {2}" -f $j, ($e / 3600), $(if ($running -contains $j) { "running" } elseif ($e -ge $total - 60) { "done" } else { "waiting" })
}
"running now: $($running.Count); scheduler for '$Prefix' alive: " + [bool](Get-Scheduler)
