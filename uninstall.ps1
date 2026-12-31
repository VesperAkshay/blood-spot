# Blood Spotlight — Uninstaller (Elevated)
# Stops installed Blood Spotlight processes, removes both scheduled tasks,
# and removes C:\Program Files\BloodSpotlight\.
#
# Usage (from an elevated PowerShell prompt):
#   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\BloodSpotlight\uninstall.ps1"
# Add -RemoveConfig to also delete %APPDATA%\BloodSpotlight\config.txt.

param(
    [switch]$RemoveConfig
)

$ErrorActionPreference = "Stop"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "ERROR: Run uninstall.ps1 in an elevated (Administrator) PowerShell terminal."
    exit 1
}

$installDir = "C:\Program Files\BloodSpotlight"
$tasks = @("BloodSpotlight-UI", "BloodSpotlight-Indexer")

foreach ($t in $tasks) {
    if (Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue) {
        try { Stop-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue } catch {}
        Unregister-ScheduledTask -TaskName $t -Confirm:$false
        Write-Host "Removed scheduled task: $t"
    } else {
        Write-Host "Task not present: $t"
    }
}

foreach ($procName in @("spotlight", "indexer")) {
    Get-Process -Name $procName -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            if ($_.Path -and ($_.Path -like "$installDir\*")) {
                Stop-Process -Id $_.Id -Force
                Write-Host "Stopped $($_.ProcessName) (PID $($_.Id))"
            }
        } catch {
            Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
            Write-Host "Stopped $($_.ProcessName) (PID $($_.Id))"
        }
    }
}
Start-Sleep -Milliseconds 400

if (Test-Path -LiteralPath $installDir) {
    # Wait briefly if Windows holds a dying image handle.
    $removed = $false
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            Remove-Item -LiteralPath $installDir -Recurse -Force
            $removed = $true
            break
        } catch {
            Start-Sleep -Milliseconds 400
        }
    }
    if (-not $removed) {
        Write-Error "ERROR: Could not fully remove $installDir. Close any open handles and retry."
        exit 1
    }
    Write-Host "Removed directory: $installDir"
} else {
    Write-Host "Directory not present: $installDir"
}

if ($RemoveConfig) {
    $cfgDir = Join-Path $env:APPDATA "BloodSpotlight"
    if (Test-Path -LiteralPath $cfgDir) {
        Remove-Item -LiteralPath $cfgDir -Recurse -Force
        Write-Host "Removed config directory: $cfgDir"
    }
} else {
    Write-Host "Config kept at %APPDATA%\BloodSpotlight\config.txt (pass -RemoveConfig to delete it)."
}

Write-Host "UNINSTALL_COMPLETE"
