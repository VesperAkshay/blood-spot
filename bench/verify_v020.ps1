# Blood Spotlight v0.2.0 elevated live verification (Phases A, B, and C)
# Run in an elevated PowerShell prompt:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File F:\blood-spotlight\bench\verify_v020.ps1
$ErrorActionPreference = "Continue"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "ERROR: Run this script in an elevated (Administrator) PowerShell terminal."
    exit 1
}

Write-Host "=== 1/4 INSTALL v0.2.0 BINARIES (index_junk=false, CACHE_VERSION=2, GDI UI) ==="
& F:\blood-spotlight\install.ps1 -SkipStart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Get-Process indexer, spotlight -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 400

# Remove old v1 cache so v2 is generated fresh with index_junk=false.
Remove-Item -LiteralPath "C:\ProgramData\BloodSpotlight\index.bin", "C:\ProgramData\BloodSpotlight\index.bin.tmp" -Force -ErrorAction SilentlyContinue

Write-Host "`n=== 2/4 START INSTALLED INDEXER & WAIT FOR READY ==="
Start-ScheduledTask -TaskName "BloodSpotlight-Indexer"
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$ready = $false
while ($sw.ElapsedMilliseconds -lt 25000) {
    $st = & "C:\Program Files\BloodSpotlight\pipe_cli.exe" status 2>&1
    if ($st -match "ready=true") { $ready = $true; break }
    Start-Sleep -Milliseconds 250
}
$sw.Stop()
Write-Host "First v2 scan + save + READY in $($sw.ElapsedMilliseconds) ms (ok=$ready)"
& "C:\Program Files\BloodSpotlight\pipe_cli.exe" status
Get-Item "C:\ProgramData\BloodSpotlight\*.bin" -ErrorAction SilentlyContinue | Select-Object Name, Length, LastWriteTime

Write-Host "`n=== 3/4 PHASE A/B QUERY BENCHMARKS (incremental, multi-term, filters, typo) ==="
$queries = @(
    "e", "ex", "exp", "expl", "explo", "explorer",
    "windows explorer",
    "chrome !dll !browser",
    "ext:pdf resume",
    "folder:downloads",
    "chrme",
    "a"
)
foreach ($q in $queries) {
    $out = & "C:\Program Files\BloodSpotlight\pipe_cli.exe" search $q 2>&1
    $hdr = ($out | Select-Object -First 2) -join " | "
    Write-Host "q='$q' :: $hdr"
}

Write-Host "`n=== 4/4 TEST OP_RECENT & START GDI UI ==="
& "C:\Program Files\BloodSpotlight\pipe_cli.exe" recent 9
Start-ScheduledTask -TaskName "BloodSpotlight-UI"
Start-Sleep -Seconds 2
Get-Process indexer, spotlight -ErrorAction SilentlyContinue | ForEach-Object {
    $p = $_.ProcessName
    $pws = (Get-Counter "\Process($p)\Working Set - Private" -ErrorAction SilentlyContinue).CounterSamples.CookedValue / 1MB
    "LIVE $p PID=$($_.Id) PrivateWS=$([math]::Round($pws,2)) MB WS=$([math]::Round($_.WorkingSet64/1MB,1)) MB"
}
Write-Host "DONE"
