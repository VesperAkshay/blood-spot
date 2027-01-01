# Builds a crisp 10.0-second assets/demo.gif from REAL captured spotlight.exe frames
# using System.Drawing (compositing) + ffmpeg 7.1 (optimal palette GIF encoding).
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$srcDir = "F:\blood-spotlight\bench\demo_frames"
$outDir = "F:\blood-spotlight\bench\demo_seq"
$outGif = "F:\blood-spotlight\assets\demo.gif"
$ffmpeg = "C:\Users\2k22c\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-7.1-full_build\bin\ffmpeg.exe"

if (Test-Path $outDir) { Remove-Item $outDir -Recurse -Force }
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

# Exact ferric.tech Iron (IRN) palette
$cBackdrop = [System.Drawing.Color]::FromArgb(255, 15, 14, 13)    # #0F0E0D
$cGrid     = [System.Drawing.Color]::FromArgb(14, 233, 229, 221)  # subtle grid
$cSurface  = [System.Drawing.Color]::FromArgb(255, 31, 30, 28)    # #1F1E1C
$cOxide    = [System.Drawing.Color]::FromArgb(255, 217, 78, 40)   # #D94E28
$cOxText   = [System.Drawing.Color]::FromArgb(255, 224, 120, 79)  # #E0784F
$cPatina   = [System.Drawing.Color]::FromArgb(255, 106, 153, 133) # #6A9985
$cInk      = [System.Drawing.Color]::FromArgb(255, 233, 229, 221) # #E9E5DD
$cLead     = [System.Drawing.Color]::FromArgb(255, 163, 156, 144) # #A39C90
$cHair     = [System.Drawing.Color]::FromArgb(55, 233, 229, 221)
$cChipFg   = [System.Drawing.Color]::FromArgb(255, 251, 247, 240) # #FBF7F0

$W = 940
$H = 842
$sfCenter = New-Object System.Drawing.StringFormat
$sfCenter.Alignment = [System.Drawing.StringAlignment]::Center
$sfCenter.LineAlignment = [System.Drawing.StringAlignment]::Center

$fMonoSm  = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fMonoMd  = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fTitle   = New-Object System.Drawing.Font("Segoe UI", 34, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fBigStat = New-Object System.Drawing.Font("Consolas", 46, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fSub     = New-Object System.Drawing.Font("Consolas", 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fPill    = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)

function New-StudioCanvas {
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear($cBackdrop)

    # Architectural grid
    $gp = New-Object System.Drawing.Pen($cGrid, 1)
    for ($gx = 0; $gx -le $W; $gx += 47) { $g.DrawLine($gp, $gx, 0, $gx, $H) }
    for ($gy = 0; $gy -le $H; $gy += 47) { $g.DrawLine($gp, 0, $gy, $W, $gy) }
    $gp.Dispose()

    # Top 2px oxide bar + outer hairline
    $bOx = New-Object System.Drawing.SolidBrush($cOxide)
    $g.FillRectangle($bOx, 0, 0, $W, 2)
    $bOx.Dispose()
    $bp = New-Object System.Drawing.Pen($cHair, 1)
    $g.DrawRectangle($bp, 0, 0, $W - 1, $H - 1)
    $bp.Dispose()

    # Top studio bar
    $bPa = New-Object System.Drawing.SolidBrush($cPatina)
    $g.FillRectangle($bPa, 32, 21, 7, 7)
    $bPa.Dispose()
    $bInk = New-Object System.Drawing.SolidBrush($cInk)
    $bLead = New-Object System.Drawing.SolidBrush($cLead)
    $g.DrawString("BLOOD SPOTLIGHT // v0.2.0", $fMonoSm, $bInk, 46, 17)
    $g.DrawString("55 MB IDLE  ·  0.00% CPU  ·  NATIVE WIN32 GDI", $fMonoSm, $bLead, 598, 17)
    $bInk.Dispose(); $bLead.Dispose()

    $hp = New-Object System.Drawing.Pen($cHair, 1)
    $g.DrawLine($hp, 32, 42, $W - 32, 42)
    $hp.Dispose()

    return @{ bmp = $bmp; g = $g }
}

function Draw-Pill($g, [string]$text, [int]$x, [int]$y, [bool]$active) {
    $sz = $g.MeasureString($text, $fPill)
    $pw = [int][Math]::Ceiling($sz.Width) + 18
    $ph = 24
    $bg = if ($active) { $cOxide } else { $cSurface }
    $fg = if ($active) { $cChipFg } else { $cLead }
    $bBg = New-Object System.Drawing.SolidBrush($bg)
    $g.FillRectangle($bBg, $x, $y, $pw, $ph)
    $bBg.Dispose()
    if (-not $active) {
        $p = New-Object System.Drawing.Pen($cHair, 1)
        $g.DrawRectangle($p, $x, $y, $pw, $ph)
        $p.Dispose()
    }
    $bFg = New-Object System.Drawing.SolidBrush($fg)
    $r = New-Object System.Drawing.RectangleF($x, $y, $pw, $ph)
    $g.DrawString($text, $fPill, $bFg, $r, $sfCenter)
    $bFg.Dispose()
    return $pw
}

function Save-Frame($bmp, [string]$path) {
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# Build exact frame timeline (each entry: file, duration_sec)
$concatLines = New-Object System.Collections.Generic.List[string]
$script:fidx = 0

function Emit-Frame($bmp, [double]$dur) {
    $name = ("f_{0:D3}.png" -f $script:fidx)
    $full = Join-Path $outDir $name
    Save-Frame $bmp $full
    $concatLines.Add("file '$name'")
    $concatLines.Add(("duration {0:F3}" -f $dur))
    $script:fidx++
}

function Draw-AppFrame([string]$pngName, [string]$badge, [string]$caption, [bool]$flashEnter) {
    $ctx = New-StudioCanvas
    $g = $ctx.g
    $imgPath = Join-Path $srcDir "$pngName.png"
    $shot = [System.Drawing.Image]::FromFile($imgPath)
    $sx = [int](($W - $shot.Width) / 2)
    $sy = 64

    # Sharp hard ferric.tech offset shadow
    $bSh = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(200, 0, 0, 0))
    $g.FillRectangle($bSh, $sx + 8, $sy + 8, $shot.Width, $shot.Height)
    $bSh.Dispose()

    $g.DrawImage($shot, $sx, $sy, $shot.Width, $shot.Height)
    $shot.Dispose()

    if ($flashEnter) {
        # Crisp oxide highlight border on row 0 ("ENTER -> OPEN")
        $pFlash = New-Object System.Drawing.Pen($cOxide, 3)
        $g.DrawRectangle($pFlash, $sx + 1, $sy + 76, $shot.Width - 2, 64)
        $pFlash.Dispose()
    }

    # Bottom caption strip (generous clearance below 9-row 706px panel)
    $by = $H - 36
    $pw = Draw-Pill $g $badge 32 ($by - 12) $flashEnter
    $bLead = New-Object System.Drawing.SolidBrush($cLead)
    $g.DrawString($caption, $fMonoMd, $bLead, 32 + $pw + 14, $by - 8)
    $bLead.Dispose()
    return $ctx.bmp
}

# 1. Opening Hook Card (0.95s)
$ctx = New-StudioCanvas
$g = $ctx.g
$bOx = New-Object System.Drawing.SolidBrush($cOxText)
$bInk = New-Object System.Drawing.SolidBrush($cInk)
$bLead = New-Object System.Drawing.SolidBrush($cLead)
$r1 = New-Object System.Drawing.RectangleF(0, 236, $W, 56)
$g.DrawString("Search on Windows was eating 369 MB.", $fTitle, $bInk, $r1, $sfCenter)
$r2 = New-Object System.Drawing.RectangleF(0, 304, $W, 60)
$g.DrawString("So I built my own — 55 MB.", $fBigStat, $bOx, $r2, $sfCenter)
$r3 = New-Object System.Drawing.RectangleF(0, 386, $W, 28)
$g.DrawString("Native Win32 GDI  ·  Own NTFS/USN engine  ·  Pure Blood 0.0.28", $fSub, $bLead, $r3, $sfCenter)
# Centered hotkey keycap
$hkTxt = "PRESS  WIN + ALT + SPACE"
$hkPw = [int][Math]::Ceiling($g.MeasureString($hkTxt, $fPill).Width) + 18
[void](Draw-Pill $g $hkTxt ([int](($W - $hkPw) / 2)) 462 $true)
$bOx.Dispose(); $bInk.Dispose(); $bLead.Dispose()
Emit-Frame $ctx.bmp 1.05

# 2. Empty Bar -> RECENT (1.20s)
Emit-Frame (Draw-AppFrame "01_recent" "RECENT" "Empty bar shows live USN recent files" $false) 1.20

# 3. Incremental explorer (0.16*5 + 1.15 = 1.95s)
Emit-Frame (Draw-AppFrame "02_e"        "TYPING" "e -> 819,361 hits" $false) 0.16
Emit-Frame (Draw-AppFrame "03_ex"       "TYPING" "ex -> narrowing previous matches" $false) 0.16
Emit-Frame (Draw-AppFrame "04_exp"      "TYPING" "exp -> SearchCache active" $false) 0.16
Emit-Frame (Draw-AppFrame "05_expl"     "TYPING" "expl -> 459 hits (~1 ms)" $false) 0.16
Emit-Frame (Draw-AppFrame "06_explo"    "TYPING" "explo -> 264 hits (0.19 ms)" $false) 0.16
Emit-Frame (Draw-AppFrame "07_explorer" "INSTANT" "explorer -> explorer.exe (0.4 ms warm / 7.97 ms cold)" $false) 1.15

# 4. Typo tolerance chrme (0.15*4 + 1.20 = 1.80s)
Emit-Frame (Draw-AppFrame "08_c"     "TYPING" "c" $false) 0.15
Emit-Frame (Draw-AppFrame "09_ch"    "TYPING" "ch" $false) 0.15
Emit-Frame (Draw-AppFrame "10_chr"   "TYPING" "chr" $false) 0.15
Emit-Frame (Draw-AppFrame "11_chrm"  "TYPING" "chrm" $false) 0.15
Emit-Frame (Draw-AppFrame "12_chrme" "TYPO FIX" "chrme -> still finds chrome.exe at #1" $false) 1.20

# 5. Multi-term AND windows explorer (0.28*2 + 1.10 = 1.66s)
Emit-Frame (Draw-AppFrame "13_win"     "MULTI-TERM" "windows" $false) 0.28
Emit-Frame (Draw-AppFrame "14_win_ex"  "MULTI-TERM" "windows exp" $false) 0.28
Emit-Frame (Draw-AppFrame "15_win_exp" "MULTI-TERM" "windows explorer -> 3 - Windows Explorer.lnk (8.4 ms)" $false) 1.10

# 6. Enter flash (0.64s)
Emit-Frame (Draw-AppFrame "15_win_exp" "ENTER -> OPEN" "Launched via non-elevated ShellExecuteW" $true) 0.64

# Vertically center end card & hook card cleanly on 842px canvas
$ctx = New-StudioCanvas
$g = $ctx.g
$bOx = New-Object System.Drawing.SolidBrush($cOxText)
$bPa = New-Object System.Drawing.SolidBrush($cPatina)
$bInk = New-Object System.Drawing.SolidBrush($cInk)
$bLead = New-Object System.Drawing.SolidBrush($cLead)

$rc1 = New-Object System.Drawing.RectangleF(0, 232, $W, 64)
$g.DrawString("369 MB  ->  55 MB", $fBigStat, $bPa, $rc1, $sfCenter)
$rc2 = New-Object System.Drawing.RectangleF(0, 286, $W, 44)
$g.DrawString("BLOOD SPOTLIGHT v0.2.0", $fTitle, $bInk, $rc2, $sfCenter)

# 3 clean stat boxes
$stats = @(
    @{ k = "INDEXED (C:\)"; v = "1.36M"; s = "51.4 MB cache" },
    @{ k = "INCREMENTAL";   v = "0.19 ms"; s = "SIMD + SearchCache" },
    @{ k = "UI PRIVATEWS";  v = "1.9 MB"; s = "0 GPU DLLs" }
)
$bx = 128
foreach ($st in $stats) {
    $bSurf = New-Object System.Drawing.SolidBrush($cSurface)
    $g.FillRectangle($bSurf, $bx, 368, 214, 96)
    $bSurf.Dispose()
    $pH = New-Object System.Drawing.Pen($cHair, 1)
    $g.DrawRectangle($pH, $bx, 368, 214, 96)
    $pH.Dispose()
    $bO = New-Object System.Drawing.SolidBrush($cOxide)
    $g.FillRectangle($bO, $bx, 368, 214, 2)
    $bO.Dispose()
    $g.DrawString($st.k, $fMonoSm, $bLead, $bx + 16, 384)
    $fV = New-Object System.Drawing.Font("Consolas", 24, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $g.DrawString($st.v, $fV, $bInk, $bx + 16, 405)
    $fV.Dispose()
    $g.DrawString($st.s, $fMonoSm, $bPa, $bx + 16, 439)
    $bx += 236
}

$rc3 = New-Object System.Drawing.RectangleF(0, 504, $W, 28)
$g.DrawString("github.com/VesperAkshay/blood-spot   ·   ferric.tech", $fSub, $bOx, $rc3, $sfCenter)
$bOx.Dispose(); $bPa.Dispose(); $bInk.Dispose(); $bLead.Dispose()
Emit-Frame $ctx.bmp 1.70

# Repeat final frame line (required by ffmpeg concat demuxer to honor last duration)
$lastName = ("f_{0:D3}.png" -f ($script:fidx - 1))
$concatLines.Add("file '$lastName'")

$concatFile = Join-Path $outDir "frames.txt"
[System.IO.File]::WriteAllLines($concatFile, $concatLines, [System.Text.Encoding]::ASCII)

# Encode crisp palette GIF via ffmpeg 7.1 (scale to 860px wide for compact GitHub size)
Write-Host "Encoding $outGif with ffmpeg 7.1..."
& $ffmpeg -y -f concat -safe 0 -i $concatFile `
    -vf "scale=860:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];[s1][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle" `
    -loop 0 $outGif 2>&1 | Select-Object -Last 6

if (Test-Path $outGif) {
    $bytes = (Get-Item $outGif).Length
    Write-Host "GIF_OK $outGif ($bytes bytes = $([math]::Round($bytes/1024,1)) KB)"
} else {
    throw "GIF creation failed!"
}
