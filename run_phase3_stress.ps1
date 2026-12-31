$ErrorActionPreference = "Stop"
$exe = "F:\blood-spotlight\scan_cli.exe"
$benchDir = "F:\blood-spotlight\bench"
$tempRoot = "C:\blood_spotlight_usn_stress_tmp"
$stopFile = "$benchDir\stop_stress.flag"
$watchLog = "$benchDir\phase3_watch.log"
$liveDump = "$benchDir\phase3_live_paths.txt"
$freshDump = "$benchDir\phase3_fresh_paths.txt"

New-Item -ItemType Directory -Force -Path $benchDir | Out-Null
Remove-Item -Force -ErrorAction SilentlyContinue $stopFile, $watchLog, $liveDump, $freshDump

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Write-Host "IsAdmin=$isAdmin"
if (-not $isAdmin) {
    Write-Host "ERROR: Run this script in an elevated (Administrator) terminal."
    exit 5
}

Write-Host "1) Starting live watcher (C:\, 5s idle CPU measurement)..."
$proc = Start-Process -FilePath $exe `
    -ArgumentList "C", "--watch", "--idle-ms", "5000", "--stop-file", $stopFile, "--dump-paths", $liveDump `
    -RedirectStandardOutput $watchLog `
    -PassThru -NoNewWindow

# Wait for READY + IDLE_CPU
for ($i = 0; $i -lt 120; $i++) {
    Start-Sleep -Milliseconds 500
    if ($proc.HasExited) {
        Write-Host "FAIL: watcher exited early ($($proc.ExitCode))"
        Get-Content $watchLog
        exit 1
    }
    if ((Test-Path $watchLog) -and ((Get-Content $watchLog -Raw) -match "IDLE_CPU")) {
        break
    }
}
Get-Content $watchLog | Select-String "READY|Idle RAM|IDLE_CPU" | ForEach-Object { Write-Host "  $_" }

# Strictly ONLY create and delete inside $tempRoot.
if (Test-Path $tempRoot) {
    Write-Host "ERROR: $tempRoot already exists! Refusing to touch it."
    New-Item -ItemType File -Force -Path $stopFile | Out-Null
    $proc.WaitForExit(15000) | Out-Null
    exit 2
}

Write-Host "2) Creating 50,000 files in $tempRoot (50 subdirs x 1,000 files)..."
$swCreate = [System.Diagnostics.Stopwatch]::StartNew()
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
for ($d = 0; $d -lt 50; $d++) {
    $sub = Join-Path $tempRoot "d$d"
    [System.IO.Directory]::CreateDirectory($sub) | Out-Null
    for ($f = 0; $f -lt 1000; $f++) {
        $p = Join-Path $sub "stress_${d}_${f}.tmp"
        [System.IO.File]::Create($p).Dispose()
    }
}
$swCreate.Stop()
Write-Host "   Created 50,000 files in $($swCreate.ElapsedMilliseconds) ms"

Write-Host "3) Waiting 3s for USN watcher to ingest all creates..."
Start-Sleep -Seconds 3

Write-Host "4) Deleting all 50,000 files + $tempRoot ..."
$swDel = [System.Diagnostics.Stopwatch]::StartNew()
for ($d = 0; $d -lt 50; $d++) {
    $sub = Join-Path $tempRoot "d$d"
    [System.IO.Directory]::Delete($sub, $true)
}
[System.IO.Directory]::Delete($tempRoot, $false)
$swDel.Stop()
Write-Host "   Deleted 50,000 files + removed $tempRoot in $($swDel.ElapsedMilliseconds) ms"
Write-Host "   Verify tempRoot exists: $(Test-Path $tempRoot)"

Write-Host "5) Waiting 4s for USN watcher to ingest deletes and trigger compaction..."
Start-Sleep -Seconds 4

Write-Host "6) Stopping watcher & dumping live index paths..."
New-Item -ItemType File -Force -Path $stopFile | Out-Null
$proc.WaitForExit(30000) | Out-Null
Remove-Item -Force -ErrorAction SilentlyContinue $stopFile

Write-Host "=== Watcher Log Summary ==="
Get-Content $watchLog | Select-String "Startup RAM|Initial scan|Entries total|Idle RAM|READY|IDLE_CPU|COMPACT|RAM before|RAM after|RESCAN|WATCH_SUMMARY|Final Watch RAM|Dumped" | ForEach-Object { Write-Host "  $_" }

Write-Host "7) Running fresh scan to compare against live index..."
& $exe C --dump-paths $freshDump

Write-Host "8) Diffing live_paths vs fresh_paths..."
$live = [System.IO.File]::ReadAllLines($liveDump)
$fresh = [System.IO.File]::ReadAllLines($freshDump)
$sLive = [System.Collections.Generic.HashSet[string]]::new($live, [System.StringComparer]::Ordinal)
$sFresh = [System.Collections.Generic.HashSet[string]]::new($fresh, [System.StringComparer]::Ordinal)
$stressLeft = @($sLive | Where-Object { $_.StartsWith($tempRoot, [System.StringComparison]::OrdinalIgnoreCase) })
$onlyLive = @($sLive | Where-Object { -not $sFresh.Contains($_) })
$onlyFresh = @($sFresh | Where-Object { -not $sLive.Contains($_) })
Write-Host "  live count         : $($live.Count)"
Write-Host "  fresh count        : $($fresh.Count)"
Write-Host "  stress remnants    : $($stressLeft.Count)"
Write-Host "  only in live       : $($onlyLive.Count)"
$onlyLive | Select-Object -First 20 | ForEach-Object { Write-Host "    - $_" }
Write-Host "  only in fresh      : $($onlyFresh.Count)"
$onlyFresh | Select-Object -First 20 | ForEach-Object { Write-Host "    + $_" }
Write-Host "DONE"
