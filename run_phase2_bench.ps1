$ErrorActionPreference = "Stop"
$exe = "F:\blood-spotlight\scan_cli.exe"
$benchDir = "F:\blood-spotlight\bench"
New-Item -ItemType Directory -Force -Path $benchDir | Out-Null

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Write-Host "IsAdmin=$isAdmin  User=$([Security.Principal.WindowsIdentity]::GetCurrent().Name)"
if (-not $isAdmin) {
    Write-Host "WARN: Shell does not report BuiltInRole::Administrator; continuing so scan_cli.exe prints exact Win32 error if denied."
}

Write-Host "=========================================================="
Write-Host "1/4 BASELINE: FrnMap, 256 KiB buffer, no trim + dump paths"
Write-Host "=========================================================="
& $exe C --backend map --buf-kb 256 --dump-paths "$benchDir\paths_map.txt" --bench

Write-Host ""
Write-Host "=========================================================="
Write-Host "2/4 BSEARCH: 48-bit MFT bsearch, 256 KiB, no trim + dump"
Write-Host "=========================================================="
& $exe C --backend bsearch --buf-kb 256 --dump-paths "$benchDir\paths_bsearch.txt" --bench

Write-Host ""
Write-Host "=========================================================="
Write-Host "3/4 BSEARCH + TRIM: 48-bit MFT bsearch, 256 KiB, trimmed"
Write-Host "=========================================================="
& $exe C --backend bsearch --trim --buf-kb 256 --bench

Write-Host ""
Write-Host "=========================================================="
Write-Host "4/4 BUFFER TEST: BSEARCH + TRIM, 1 MiB buffer"
Write-Host "=========================================================="
& $exe C --backend bsearch --trim --buf-kb 1024 --bench

Write-Host ""
Write-Host "=========================================================="
Write-Host "DIFF: paths_map.txt vs paths_bsearch.txt"
Write-Host "=========================================================="
$a = [System.IO.File]::ReadAllLines("$benchDir\paths_map.txt")
$b = [System.IO.File]::ReadAllLines("$benchDir\paths_bsearch.txt")
$sa = [System.Collections.Generic.HashSet[string]]::new($a, [System.StringComparer]::Ordinal)
$sb = [System.Collections.Generic.HashSet[string]]::new($b, [System.StringComparer]::Ordinal)
$onlyMap = @($sa | Where-Object { -not $sb.Contains($_) })
$onlyBsearch = @($sb | Where-Object { -not $sa.Contains($_) })
Write-Host "map lines     : $($a.Count) (unique: $($sa.Count))"
Write-Host "bsearch lines : $($b.Count) (unique: $($sb.Count))"
Write-Host "only in map   : $($onlyMap.Count)"
$onlyMap | Select-Object -First 30 | ForEach-Object { Write-Host "  - $_" }
Write-Host "only in bsearch: $($onlyBsearch.Count)"
$onlyBsearch | Select-Object -First 30 | ForEach-Object { Write-Host "  + $_" }
Write-Host "DONE"
