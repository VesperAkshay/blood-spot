# Step 2 elevated verification script (cache cold/warm load, corruption rejection, search latency).
# Run from an elevated PowerShell prompt:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File F:\blood-spotlight\bench\verify_step2.ps1
$ErrorActionPreference = "Continue"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "ERROR: Run this script in an elevated (Administrator) PowerShell terminal."
    exit 1
}

$cacheDir = "C:\ProgramData\BloodSpotlight"
$cacheFile = Join-Path $cacheDir "index.bin"
$tmpCache = "F:\blood-spotlight\bench\test_cache.bin"
$stopFlag = "F:\blood-spotlight\bench\stop_step2.flag"
Remove-Item -LiteralPath $tmpCache, "$tmpCache.tmp", $stopFlag -Force -ErrorAction SilentlyContinue

Write-Host "=== 1/4 INSTALL NEW BINARIES + LOCK ACLs + SET PRIORITY=4 DELAY=0s ==="
& F:\blood-spotlight\install.ps1 -SkipStart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Also stop any stray indexer holding the pipe.
Get-Process indexer, spotlight -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 400

Write-Host "`n=== 2/4 COLD START (NO CACHE -> FULL SCAN + SAVE) ==="
$p1 = Start-Process -FilePath "C:\Program Files\BloodSpotlight\indexer.exe" `
    -ArgumentList @("C","--dev","--cache",$tmpCache,"--stop-file",$stopFlag,"--idle-ms","1000") `
    -RedirectStandardOutput "F:\blood-spotlight\bench\step2_cold.log" `
    -RedirectStandardError  "F:\blood-spotlight\bench\step2_cold.err" `
    -WindowStyle Hidden -PassThru
$t0 = [System.Diagnostics.Stopwatch]::StartNew()
$sawReady = $false
while ($t0.ElapsedMilliseconds -lt 30000) {
    $txt = Get-Content "F:\blood-spotlight\bench\step2_cold.log" -Raw -ErrorAction SilentlyContinue
    if ($txt -match "READY ") { $sawReady = $true; break }
    Start-Sleep -Milliseconds 100
}
$t0.Stop()
Write-Host "Cold wall to READY: $($t0.ElapsedMilliseconds) ms (ok=$sawReady)"
Get-Content "F:\blood-spotlight\bench\step2_cold.log"
New-Item -ItemType File -Path $stopFlag -Force | Out-Null
$p1.WaitForExit(15000) | Out-Null
Remove-Item -LiteralPath $stopFlag -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 300

Write-Host "`n=== 3/4 WARM START (FROM CACHE + USN REPLAY + SEARCH BENCH) ==="
$p2 = Start-Process -FilePath "C:\Program Files\BloodSpotlight\indexer.exe" `
    -ArgumentList @("C","--dev","--cache",$tmpCache,"--stop-file",$stopFlag,"--idle-ms","1000") `
    -RedirectStandardOutput "F:\blood-spotlight\bench\step2_warm.log" `
    -RedirectStandardError  "F:\blood-spotlight\bench\step2_warm.err" `
    -WindowStyle Hidden -PassThru
$t1 = [System.Diagnostics.Stopwatch]::StartNew()
$sawReady2 = $false
while ($t1.ElapsedMilliseconds -lt 30000) {
    $txt = Get-Content "F:\blood-spotlight\bench\step2_warm.log" -Raw -ErrorAction SilentlyContinue
    if ($txt -match "READY ") { $sawReady2 = $true; break }
    Start-Sleep -Milliseconds 50
}
$t1.Stop()
Write-Host "Warm wall to READY: $($t1.ElapsedMilliseconds) ms (ok=$sawReady2)"
Get-Content "F:\blood-spotlight\bench\step2_warm.log"

Write-Host "`n--- Search Latency (cold then warm) ---"
foreach ($q in @("explorer","explorer","explorer","terminal","terminal","chrome","chrome","settings","exe","a","a")) {
    $out = & "C:\Program Files\BloodSpotlight\pipe_cli.exe" search $q 2>&1
    $hdr = ($out | Select-Object -First 2) -join " | "
    Write-Host "q=$q :: $hdr"
}

New-Item -ItemType File -Path $stopFlag -Force | Out-Null
$p2.WaitForExit(15000) | Out-Null
Remove-Item -LiteralPath $stopFlag -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 300

Write-Host "`n=== 4/4 CORRUPT CACHE TEST (FLIP 1 BYTE -> MUST REJECT & RESCAN) ==="
if (Test-Path -LiteralPath $tmpCache) {
    $fs = [System.IO.File]::Open($tmpCache, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite)
    $fs.Seek(1024, [System.IO.SeekOrigin]::Begin) | Out-Null
    $b = $fs.ReadByte()
    $fs.Seek(1024, [System.IO.SeekOrigin]::Begin) | Out-Null
    $fs.WriteByte(($b -bxor 0xFF))
    $fs.Close()
}
$p3 = Start-Process -FilePath "C:\Program Files\BloodSpotlight\indexer.exe" `
    -ArgumentList @("C","--dev","--cache",$tmpCache,"--stop-file",$stopFlag) `
    -RedirectStandardOutput "F:\blood-spotlight\bench\step2_corrupt.log" `
    -RedirectStandardError  "F:\blood-spotlight\bench\step2_corrupt.err" `
    -WindowStyle Hidden -PassThru
$t2 = [System.Diagnostics.Stopwatch]::StartNew()
while ($t2.ElapsedMilliseconds -lt 30000) {
    $txt = Get-Content "F:\blood-spotlight\bench\step2_corrupt.log" -Raw -ErrorAction SilentlyContinue
    if ($txt -match "READY ") { break }
    Start-Sleep -Milliseconds 100
}
Get-Content "F:\blood-spotlight\bench\step2_corrupt.log"
New-Item -ItemType File -Path $stopFlag -Force | Out-Null
$p3.WaitForExit(15000) | Out-Null
Remove-Item -LiteralPath $stopFlag, $tmpCache, "$tmpCache.tmp" -Force -ErrorAction SilentlyContinue

Write-Host "`n=== STARTING INSTALLED TASKS (PRODUCTION CACHE) ==="
Start-ScheduledTask -TaskName "BloodSpotlight-Indexer"
Start-Sleep -Seconds 2
Start-ScheduledTask -TaskName "BloodSpotlight-UI"
Start-Sleep -Seconds 4
& "C:\Program Files\BloodSpotlight\pipe_cli.exe" status
Write-Host "DONE"
