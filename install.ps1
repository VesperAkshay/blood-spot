# Blood Spotlight — Windows Installer (Elevated)
# Installs Blood Spotlight to C:\Program Files\BloodSpotlight\ (Admin-writable only)
# and registers per-user logon tasks strictly for the specified main account (default: 2k22c):
#   - BloodSpotlight-Indexer : RunLevel Highest (elevated, read-only NTFS scan + USN journal)
#   - BloodSpotlight-UI      : RunLevel Limited (normal non-elevated user, never Admin)
#
# Usage (from an elevated PowerShell prompt):
#   powershell -NoProfile -ExecutionPolicy Bypass -File F:\blood-spotlight\install.ps1
# Optional:
#   -TargetUser "2k22c"   (defaults to "2k22c")
#   -Drive "C"            (defaults to "C")
#   -SkipStart            (register tasks without starting immediately)

param(
    [string]$TargetUser = "2k22c",
    [string]$Drive = "C",
    [switch]$SkipStart
)

$ErrorActionPreference = "Stop"

# Verify elevation.
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "ERROR: Run install.ps1 in an elevated (Administrator) PowerShell terminal."
    exit 1
}

# Verify TargetUser exists and resolve DOMAIN\User + SID.
$acct = New-Object Security.Principal.NTAccount($env:COMPUTERNAME, $TargetUser)
try {
    $sid = $acct.Translate([Security.Principal.SecurityIdentifier])
} catch {
    Write-Error "ERROR: Could not resolve local account '$env:COMPUTERNAME\$TargetUser'."
    exit 1
}
$userId = "$env:COMPUTERNAME\$TargetUser"
Write-Host "Installing Blood Spotlight for account ONLY: $userId ($($sid.Value))"

$srcRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$distDir = Join-Path $srcRoot "dist"
$installDir = "C:\Program Files\BloodSpotlight"

foreach ($bin in @("indexer.exe", "spotlight.exe", "pipe_cli.exe")) {
    $src = Join-Path $distDir $bin
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Error "ERROR: Missing built binary: $src"
        exit 1
    }
}

# Stop any already-installed Blood Spotlight processes before overwriting binaries.
foreach ($procName in @("spotlight", "indexer")) {
    Get-Process -Name $procName -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            if ($_.Path -and ($_.Path -like "$installDir\*")) {
                Write-Host "Stopping existing $($_.ProcessName) (PID $($_.Id))..."
                Stop-Process -Id $_.Id -Force
            }
        } catch {
            # Ignore inaccessible processes outside installDir.
        }
    }
}
Start-Sleep -Milliseconds 300

# Create C:\Program Files\BloodSpotlight (inherits safe Admin-only write ACL from Program Files).
if (-not (Test-Path -LiteralPath $installDir)) {
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
}

Copy-Item -LiteralPath (Join-Path $distDir "indexer.exe")   -Destination (Join-Path $installDir "indexer.exe")   -Force
Copy-Item -LiteralPath (Join-Path $distDir "spotlight.exe") -Destination (Join-Path $installDir "spotlight.exe") -Force
Copy-Item -LiteralPath (Join-Path $distDir "pipe_cli.exe")  -Destination (Join-Path $installDir "pipe_cli.exe")  -Force
Copy-Item -LiteralPath (Join-Path $srcRoot "uninstall.ps1") -Destination (Join-Path $installDir "uninstall.ps1") -Force
if (Test-Path -LiteralPath (Join-Path $srcRoot "README.md")) {
    Copy-Item -LiteralPath (Join-Path $srcRoot "README.md") -Destination (Join-Path $installDir "README.md") -Force
}

# Explicitly confirm Program Files ACL prevents normal users from overwriting the elevated binary.
icacls.exe $installDir /inheritance:d | Out-Null
icacls.exe $installDir /grant:r "NT AUTHORITY\SYSTEM:(OI)(CI)F" "BUILTIN\Administrators:(OI)(CI)F" "BUILTIN\Users:(OI)(CI)RX" | Out-Null
Write-Host "Locked down ACL on $installDir (Users: Read & Execute only; Admins/SYSTEM: Full)."

# Create protected cache directory for verified index.bin (Admins/SYSTEM write only; Users read-only).
$cacheDir = "C:\ProgramData\BloodSpotlight"
if (-not (Test-Path -LiteralPath $cacheDir)) {
    New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
}
icacls.exe $cacheDir /inheritance:r | Out-Null
icacls.exe $cacheDir /remove:g "CREATOR OWNER" "BUILTIN\Users" | Out-Null
icacls.exe $cacheDir /grant:r "NT AUTHORITY\SYSTEM:(OI)(CI)F" "BUILTIN\Administrators:(OI)(CI)F" "BUILTIN\Users:(OI)(CI)RX" | Out-Null
Write-Host "Locked down ACL on $cacheDir (index cache writable by Admins/SYSTEM only)."

# Prepare hidden launcher command arguments so no console window flashes and zero PowerShell wrapper stays resident.
$driveUpper = $Drive.Trim().TrimEnd(':').ToUpper()
$indexerExe = Join-Path $installDir "indexer.exe"
$uiExe      = Join-Path $installDir "spotlight.exe"
$psExe      = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

$idxArgs = "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"Start-Process -FilePath '$indexerExe' -ArgumentList '$driveUpper','--user','$TargetUser' -WindowStyle Hidden`""
$uiArgs  = "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"Start-Process -FilePath '$uiExe' -ArgumentList '--start-hidden' -WindowStyle Hidden`""

$idxTaskSettings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -Priority 4 `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -Hidden

$uiTaskSettings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -Priority 4 `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -Hidden

# Task 1: Elevated Indexer (scoped strictly to TargetUser so its pipe SID matches the UI's SID).
$idxTaskName = "BloodSpotlight-Indexer"
$idxAction   = New-ScheduledTaskAction -Execute $psExe -Argument $idxArgs -WorkingDirectory $installDir
$idxTrigger  = New-ScheduledTaskTrigger -AtLogOn -User $userId
$idxTrigger.Delay = "PT0S"
$idxPrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Highest
Unregister-ScheduledTask -TaskName $idxTaskName -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName $idxTaskName -Action $idxAction -Trigger $idxTrigger -Principal $idxPrincipal -Settings $idxTaskSettings -Description "Blood Spotlight elevated read-only NTFS indexer (runs for $userId only)." | Out-Null
Write-Host "Registered task: $idxTaskName (AtLogOn=$userId, RunLevel=Highest, Priority=4, Delay=0s)"

# Task 2: Normal-user Floating UI (strictly RunLevel Limited — NEVER elevated).
$uiTaskName = "BloodSpotlight-UI"
$uiAction   = New-ScheduledTaskAction -Execute $psExe -Argument $uiArgs -WorkingDirectory $installDir
$uiTrigger  = New-ScheduledTaskTrigger -AtLogOn -User $userId
$uiTrigger.Delay = "PT1S"
$uiPrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
Unregister-ScheduledTask -TaskName $uiTaskName -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName $uiTaskName -Action $uiAction -Trigger $uiTrigger -Principal $uiPrincipal -Settings $uiTaskSettings -Description "Blood Spotlight non-elevated floating search UI (runs for $userId only)." | Out-Null
Write-Host "Registered task: $uiTaskName (AtLogOn=$userId, RunLevel=Limited, Priority=4, Delay=1s)"

# Ensure config directory exists for TargetUser (do not overwrite an existing config.txt).
$userProfilePath = "C:\Users\$TargetUser"
if (Test-Path -LiteralPath $userProfilePath) {
    $cfgDir = Join-Path $userProfilePath "AppData\Roaming\BloodSpotlight"
    if (-not (Test-Path -LiteralPath $cfgDir)) {
        New-Item -ItemType Directory -Path $cfgDir -Force | Out-Null
    }
    $cfgPath = Join-Path $cfgDir "config.txt"
    if (-not (Test-Path -LiteralPath $cfgPath)) {
        $defaultCfg = @(
            "# Blood Spotlight configuration"
            "# Hotkey fallback order if busy: Alt+Space -> Win+Alt+Space -> Ctrl+Shift+Space -> Ctrl+Alt+K"
            "# hotkey=Alt+Space"
            ""
            "# Hide results from other users' profiles (e.g. C:\Users\proof) by default."
            "# Set to true and restart indexer to include them (still ranked below your account)."
            "show_other_users=false"
        ) -join "`r`n"
        [System.IO.File]::WriteAllText($cfgPath, $defaultCfg + "`r`n", [System.Text.Encoding]::UTF8)
        Write-Host "Created default config: $cfgPath"
    }
}

if (-not $SkipStart) {
    Write-Host "Starting tasks now..."
    Start-ScheduledTask -TaskName $idxTaskName
    Start-Sleep -Seconds 3
    Start-ScheduledTask -TaskName $uiTaskName
    Start-Sleep -Seconds 2
}

Write-Host ""
Write-Host "INSTALL_COMPLETE"
Write-Host "  Install dir : $installDir"
Write-Host "  Account     : $userId only"
Write-Host "  Tasks       : $idxTaskName (Highest), $uiTaskName (Limited)"
Write-Host "  Uninstall   : powershell -NoProfile -ExecutionPolicy Bypass -File `"$installDir\uninstall.ps1`""
