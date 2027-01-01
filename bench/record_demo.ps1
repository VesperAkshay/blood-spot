param(
  [string]$SpotlightExe = "C:\Program Files\BloodSpotlight\spotlight.exe",
  [string]$FfmpegExe    = "",
  [string]$OutMp4       = "F:\blood-spotlight\bench\demo.mp4",
  [string]$OutGif       = "F:\blood-spotlight\assets\demo.gif",
  [int]$CaptureW        = 1120,
  [int]$CaptureH        = 820,
  [switch]$PressEnter,
  [switch]$SkipBackdrop,
  [switch]$UseLiveHotkey
)

$ErrorActionPreference = "Stop"

if (-not $FfmpegExe) {
  $cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
  if ($cmd) { $FfmpegExe = $cmd.Source }
}
if (-not $FfmpegExe -or -not (Test-Path $FfmpegExe)) {
  throw "ffmpeg.exe not found. Install ffmpeg or pass -FfmpegExe."
}
if (-not (Test-Path $SpotlightExe)) {
  throw "spotlight.exe not found at $SpotlightExe"
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class DemoInput {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int idx);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern short VkKeyScan(char ch);
  [DllImport("user32.dll")] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr childAfter, string cls, string title);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }

  const uint KEYEVENTF_KEYUP = 0x0002;
  public const uint SWP_NOSIZE = 0x0001;
  public const uint SWP_NOMOVE = 0x0002;
  public const uint SWP_NOZORDER = 0x0004;
  public const uint SWP_NOACTIVATE = 0x0010;
  public const uint SWP_SHOWWINDOW = 0x0040;
  public const byte VK_BACK = 0x08;
  public const byte VK_RETURN = 0x0D;
  public const byte VK_ESCAPE = 0x1B;
  public const byte VK_CONTROL = 0x11;
  public const byte VK_A = 0x41;

  public static void TapKey(byte vk) {
    keybd_event(vk, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(24);
    keybd_event(vk, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
  }
  public static void CtrlA() {
    keybd_event(VK_CONTROL, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(20);
    keybd_event(VK_A, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(24);
    keybd_event(VK_A, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
    keybd_event(VK_CONTROL, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
  }
  public static void TypeChar(char c) {
    short v = VkKeyScan(c);
    byte vk = (byte)(v & 0xFF);
    if (vk == 0xFF) return;
    TapKey(vk);
  }
  public static IntPtr FindWindowForPid(uint targetPid) {
    IntPtr cur = IntPtr.Zero;
    while (true) {
      cur = FindWindowEx(IntPtr.Zero, cur, "BloodSpotlightGdiV1", null);
      if (cur == IntPtr.Zero) return IntPtr.Zero;
      uint pid = 0;
      GetWindowThreadProcessId(cur, out pid);
      if (pid == targetPid) return cur;
    }
  }
}
"@

[DemoInput]::SetProcessDPIAware() | Out-Null
$sw = [DemoInput]::GetSystemMetrics(0)
$sh = [DemoInput]::GetSystemMetrics(1)
$capX = [int](($sw - $CaptureW) / 2)
$capY = [int](($sh - $CaptureH) / 2)
# Ensure even dimensions for H.264
if ($CaptureW % 2 -ne 0) { $CaptureW-- }
if ($CaptureH % 2 -ne 0) { $CaptureH-- }

Write-Host "Screen=${sw}x${sh} Capture=${CaptureW}x${CaptureH} @ (${capX},${capY})"

$form = $null
$statusLabel = $null
$pillLabel = $null
$script:activeSpotHwnd = [IntPtr]::Zero
$HWND_TOPMOST = [IntPtr](-1)
function Set-Hud([string]$pillText, [bool]$highlight = $false) {
  if ($null -eq $pillLabel) { return }
  $pillLabel.Text = $pillText
  if ($highlight) {
    $pillLabel.BackColor = [System.Drawing.Color]::FromArgb(212, 18, 31)
    $pillLabel.ForeColor = [System.Drawing.Color]::FromArgb(255, 255, 255)
  } else {
    $pillLabel.BackColor = [System.Drawing.Color]::FromArgb(28, 22, 24)
    $pillLabel.ForeColor = [System.Drawing.Color]::FromArgb(243, 238, 230)
  }
  $form.Refresh()
  if ($script:activeSpotHwnd -ne [IntPtr]::Zero) {
    [DemoInput]::SetWindowPos($script:activeSpotHwnd, $HWND_TOPMOST, 0, 0, 0, 0, ([DemoInput]::SWP_NOMOVE -bor [DemoInput]::SWP_NOSIZE -bor [DemoInput]::SWP_NOACTIVATE)) | Out-Null
  }
  [System.Windows.Forms.Application]::DoEvents()
}

if (-not $SkipBackdrop) {
  $form = New-Object System.Windows.Forms.Form
  $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
  $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
  $form.Bounds = New-Object System.Drawing.Rectangle($capX, $capY, $CaptureW, $CaptureH)
  $form.BackColor = [System.Drawing.Color]::FromArgb(8, 7, 8)
  $form.ShowInTaskbar = $false

  $form.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rect = New-Object System.Drawing.Rectangle(0, 0, $s.Width, $s.Height)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddEllipse([int]($s.Width * 0.08), [int](-$s.Height * 0.05), [int]($s.Width * 0.84), [int]($s.Height * 0.92))
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($path)
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb(72, 160, 20, 30)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 8, 7, 8))
    $g.FillRectangle($pgb, $rect)
    $pgb.Dispose(); $path.Dispose()

    # Subtle outer frame + top accent rule
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(46, 243, 238, 230), 1)
    $g.DrawRectangle($pen, 0, 0, $s.Width - 1, $s.Height - 1)
    $pen.Dispose()

    $accent = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(212, 18, 31))
    $g.FillRectangle($accent, 0, 0, $s.Width, 3)
    $accent.Dispose()
  })

  $statusLabel = New-Object System.Windows.Forms.Label
  $statusLabel.Text = "BLOOD SPOT v0.2.1  ·  LIVE NTFS INDEX"
  $statusLabel.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
  $statusLabel.ForeColor = [System.Drawing.Color]::FromArgb(185, 178, 172)
  $statusLabel.BackColor = [System.Drawing.Color]::Transparent
  $statusLabel.AutoSize = $true
  $statusLabel.Location = New-Object System.Drawing.Point(28, ($CaptureH - 42))
  $form.Controls.Add($statusLabel)

  $pillLabel = New-Object System.Windows.Forms.Label
  $pillLabel.Text = "READY"
  $pillLabel.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
  $pillLabel.ForeColor = [System.Drawing.Color]::FromArgb(243, 238, 230)
  $pillLabel.BackColor = [System.Drawing.Color]::FromArgb(28, 22, 24)
  $pillLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
  $pillLabel.Size = New-Object System.Drawing.Size(220, 32)
  $pillLabel.Location = New-Object System.Drawing.Point(($CaptureW - 248), ($CaptureH - 50))
  $form.Controls.Add($pillLabel)

  $form.Show()
  $form.TopMost = $true
  $form.Bounds = New-Object System.Drawing.Rectangle($capX, $capY, $CaptureW, $CaptureH)
  $form.Activate()
  $form.Refresh()
  [System.Windows.Forms.Application]::DoEvents()
}

# Put cursor inside backdrop so spotlight centers right over it
[DemoInput]::SetCursorPos([int]($sw / 2), [int]($sh / 2)) | Out-Null

$rawMkv = Join-Path ([System.IO.Path]::GetDirectoryName($OutMp4)) "_demo_raw.mkv"
New-Item -ItemType Directory -Force -Path ([System.IO.Path]::GetDirectoryName($OutMp4)) | Out-Null
New-Item -ItemType Directory -Force -Path ([System.IO.Path]::GetDirectoryName($OutGif)) | Out-Null
if (Test-Path $rawMkv) { Remove-Item $rawMkv -Force }

$ffArgs = @(
  "-hide_banner", "-loglevel", "error", "-y",
  "-f", "gdigrab",
  "-framerate", "30",
  "-draw_mouse", "0",
  "-offset_x", "$capX",
  "-offset_y", "$capY",
  "-video_size", "${CaptureW}x${CaptureH}",
  "-i", "desktop",
  "-c:v", "libx264", "-preset", "ultrafast", "-crf", "16",
  "-pix_fmt", "yuv420p",
  $rawMkv
)
$psi = New-Object System.Diagnostics.ProcessStartInfo($FfmpegExe, ($ffArgs -join " "))
$psi.UseShellExecute = $false
$psi.RedirectStandardInput = $true
$psi.RedirectStandardError = $true
$psi.CreateNoWindow = $true
$ffProc = [System.Diagnostics.Process]::Start($psi)

function Pump-Sleep([int]$ms) {
  $end = [DateTime]::UtcNow.AddMilliseconds($ms)
  while ([DateTime]::UtcNow -lt $end) {
    if ($form) { [System.Windows.Forms.Application]::DoEvents() }
    Start-Sleep -Milliseconds 20
  }
}

$restartedTask = $false
$spotProc = $null
try {
  if ($UseLiveHotkey) {
    $existing = Get-Process -Name spotlight -ErrorAction SilentlyContinue
    if ($existing) {
      $existing | Stop-Process -Force -ErrorAction SilentlyContinue
      Start-Sleep -Milliseconds 300
      $restartedTask = $true
    }
  }

  # Give ffmpeg time to grab initial frames
  Pump-Sleep 750
  Set-Hud "Alt + Space" $true
  Pump-Sleep 420

  # Launch a clean temporary Spotlight window using the live installed indexer
  $spotArgs = @("--theme", "iron")
  if (-not $UseLiveHotkey) { $spotArgs += @("--hotkey", "Ctrl+Alt+Shift+K") }
  $spotProc = Start-Process -FilePath $SpotlightExe -ArgumentList $spotArgs -PassThru
  $hwnd = [IntPtr]::Zero
  for ($i = 0; $i -lt 50; $i++) {
    Pump-Sleep 40
    $hwnd = [DemoInput]::FindWindowForPid([uint32]$spotProc.Id)
    if ($hwnd -ne [IntPtr]::Zero -and [DemoInput]::IsWindowVisible($hwnd)) { break }
  }
  if ($hwnd -eq [IntPtr]::Zero) { throw "Could not find launched Blood Spot window" }

  # Anchor dead-center immediately (exact 875px at 125% DPI; avoid resizing or DoEvents delay)
  $script:activeSpotHwnd = $hwnd
  $r = New-Object DemoInput+RECT
  [DemoInput]::GetWindowRect($hwnd, [ref]$r) | Out-Null
  $pw = [Math]::Max(($r.R - $r.L), 875)
  $tx = $capX + [int](($CaptureW - $pw) / 2)
  $ty = $capY + 52
  Write-Host "Spotlight RECT=$($r.L),$($r.T),$($r.R),$($r.B) using pw=${pw} -> anchor=($tx,$ty)"
  [DemoInput]::SetWindowPos($hwnd, $HWND_TOPMOST, $tx, $ty, 0, 0, ([DemoInput]::SWP_NOSIZE -bor [DemoInput]::SWP_SHOWWINDOW)) | Out-Null
  [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
  Start-Sleep -Milliseconds 120
  Write-Host ("VIS_AFTER_ANCHOR=" + [DemoInput]::IsWindowVisible($hwnd))
  if (-not [DemoInput]::IsWindowVisible($hwnd)) {
    Write-Host "Re-opening via Alt+Space..."
    [DemoInput]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 30
    [DemoInput]::TapKey(0x20)
    [DemoInput]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 250
    [DemoInput]::SetWindowPos($hwnd, $HWND_TOPMOST, $tx, $ty, 0, 0, ([DemoInput]::SWP_NOSIZE -bor [DemoInput]::SWP_SHOWWINDOW)) | Out-Null
    [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
    Write-Host ("VIS_AFTER_HOTKEY=" + [DemoInput]::IsWindowVisible($hwnd))
  }

  # Beat 1: Show Recent files (let OP_RECENT populate cleanly)
  Pump-Sleep 750
  Set-Hud "RECENT FILES" $false
  Pump-Sleep 1400

  # Beat 2: Type "explorer"
  Set-Hud "TYPE: explorer" $true
  foreach ($ch in "explorer".ToCharArray()) {
    [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
    [DemoInput]::TypeChar($ch)
    Pump-Sleep 90
  }
  Set-Hud "EXPLORER.EXE" $false
  Pump-Sleep 1650

  # Beat 3: Clear & type typo "chrme"
  Set-Hud "Ctrl+A  Backspace" $false
  [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
  [DemoInput]::CtrlA()
  Pump-Sleep 120
  [DemoInput]::TapKey([DemoInput]::VK_BACK)
  Pump-Sleep 350

  Set-Hud "TYPO: chrme" $true
  foreach ($ch in "chrme".ToCharArray()) {
    [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
    [DemoInput]::TypeChar($ch)
    Pump-Sleep 115
  }
  Set-Hud "FUZZY -> chrome.exe" $false
  Pump-Sleep 1850

  # Beat 4: Clear, type "explorer", show Enter -> OPEN beat
  [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
  [DemoInput]::CtrlA()
  Pump-Sleep 90
  [DemoInput]::TapKey([DemoInput]::VK_BACK)
  Pump-Sleep 220
  Set-Hud "OPEN: explorer" $true
  foreach ($ch in "explorer".ToCharArray()) {
    [DemoInput]::SetForegroundWindow($hwnd) | Out-Null
    [DemoInput]::TypeChar($ch)
    Pump-Sleep 55
  }
  Pump-Sleep 550
  Set-Hud "Enter -> OPEN" $true
  if ($PressEnter) {
    [DemoInput]::TapKey([DemoInput]::VK_RETURN)
    Pump-Sleep 160
  } else {
    Pump-Sleep 700
  }
}
finally {
  try {
    if ($ffProc -and -not $ffProc.HasExited) {
      $ffProc.StandardInput.WriteLine("q")
      $ffProc.StandardInput.Flush()
      $ffProc.WaitForExit(5000) | Out-Null
      if (-not $ffProc.HasExited) { $ffProc.Kill() }
    }
  } catch {}
  if ($spotProc -and -not $spotProc.HasExited) {
    Stop-Process -Id $spotProc.Id -Force -ErrorAction SilentlyContinue
  }
  if ($restartedTask) {
    Start-Sleep -Milliseconds 200
    Start-ScheduledTask -TaskName "BloodSpotlight-UI" -ErrorAction SilentlyContinue
  }
  if ($form) {
    $form.Close()
    $form.Dispose()
  }
}

if (-not (Test-Path $rawMkv)) { throw "Raw capture missing: $rawMkv" }

Write-Host "Encoding final MP4 -> $OutMp4"
& $FfmpegExe -hide_banner -loglevel error -y -i $rawMkv -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart $OutMp4
if ($LASTEXITCODE -ne 0) { throw "MP4 encode failed" }

Write-Host "Encoding palette-optimized GIF -> $OutGif"
$pal = Join-Path ([System.IO.Path]::GetDirectoryName($OutMp4)) "_demo_palette.png"
& $FfmpegExe -hide_banner -loglevel error -y -i $rawMkv -vf "fps=12,scale=800:-1:flags=lanczos,palettegen=max_colors=96:stats_mode=diff" $pal
& $FfmpegExe -hide_banner -loglevel error -y -i $rawMkv -i $pal -lavfi "fps=12,scale=800:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=sierra2_4a:diff_mode=rectangle" -loop 0 $OutGif
Remove-Item $pal, $rawMkv -Force -ErrorAction SilentlyContinue

# Generate a quick 6-frame contact sheet to visually review beats
$sheet = Join-Path ([System.IO.Path]::GetDirectoryName($OutMp4)) "_demo_sheet.png"
& $FfmpegExe -hide_banner -loglevel error -y -i $OutMp4 -vf "fps=0.6,scale=480:-1,tile=3x2" -frames:v 1 $sheet

Write-Host ("DONE MP4=" + [math]::Round((Get-Item $OutMp4).Length / 1KB, 1) + "KB GIF=" + [math]::Round((Get-Item $OutGif).Length / 1KB, 1) + "KB")
Write-Host ("SHEET=" + $sheet)
