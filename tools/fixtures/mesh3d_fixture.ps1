param(
    [string]$ShellRoot = "c:\Users\glwex\Documents\GitHub\SSF2 Mod Manager Test Build\SSF2 Shell",
    [string]$StageId = "Final_Destination2",
    [string]$OutScreenshot = "C:\Users\glwex\.gemini\antigravity\brain\4766b219-7fcd-4a36-8bbb-5e58f2f9d649\mesh3d_ssf2_live.png",
    [int]$TimeoutSec = 40
)
$ErrorActionPreference = "Stop"

Get-Process -Name "SSF2" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 500

$aneLog = Join-Path $env:TEMP "mesh3d_ane.log"
if (Test-Path $aneLog) { Remove-Item $aneLog -Force }

$stateDir = Join-Path $ShellRoot "expansions\state"
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
$gameLog = Join-Path $stateDir "game.log"
if (Test-Path $gameLog) { Remove-Item $gameLog -Force }

$launchJson = @{
    screen = "css"
    bootIntro = "skip"
    match = @{
        stage = $StageId
        players = @(
            @{ character = "mario"; cpu = $true; level = 3 },
            @{ character = "sonic"; cpu = $true; level = 3 }
        )
    }
} | ConvertTo-Json -Depth 6

$launchPath = Join-Path $stateDir "launch.json"
[IO.File]::WriteAllText($launchPath, $launchJson, (New-Object Text.UTF8Encoding $false))

$exe = Join-Path $ShellRoot "SSF2.exe"
Write-Host "[fixture] Launching $exe -> stage=$StageId ..."
$proc = Start-Process -FilePath $exe -WorkingDirectory $ShellRoot -PassThru

$sw = [Diagnostics.Stopwatch]::StartNew()
$matchStarted = $false
$rendered3d = $false

while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec -and -not $proc.HasExited) {
    Start-Sleep -Milliseconds 500
    if (-not $matchStarted -and (Test-Path $gameLog)) {
        $txt = Get-Content $gameLog -Raw -ErrorAction SilentlyContinue
        if ($txt -match "startMatch.*stage=$StageId") {
            $matchStarted = $true
            Write-Host "[fixture] Match started at $([math]::Round($sw.Elapsed.TotalSeconds,1))s"
        }
    }
    if (Test-Path $aneLog) {
        $atxt = Get-Content $aneLog -Raw -ErrorAction SilentlyContinue
        if ($atxt -match "\[render\] OK") {
            $rendered3d = $true
            Write-Host "[fixture] Mesh3DANE [render] OK at $([math]::Round($sw.Elapsed.TotalSeconds,1))s!"
            break
        }
    }
    if ($matchStarted -and $sw.Elapsed.TotalSeconds -gt 28) {
        break
    }
}

Start-Sleep -Milliseconds 7000
if (Test-Path $aneLog) {
    $atxt = Get-Content $aneLog -Raw -ErrorAction SilentlyContinue
    if ($atxt -match "\[render\] OK") { $rendered3d = $true }
}

Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class WinCap {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@

if (-not $proc.HasExited) {
    [WinCap]::SetProcessDPIAware() | Out-Null
    $proc.Refresh()
    $hwnd = $proc.MainWindowHandle
    if ($hwnd -ne [IntPtr]::Zero) {
        [WinCap]::SetForegroundWindow($hwnd) | Out-Null
        Start-Sleep -Milliseconds 300
        $rect = New-Object WinCap+RECT
        [WinCap]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
        $w = [Math]::Max(1, $rect.Right - $rect.Left)
        $h = [Math]::Max(1, $rect.Bottom - $rect.Top)
        $bmp = New-Object System.Drawing.Bitmap($w, $h)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $hdc = $g.GetHdc()
        [WinCap]::PrintWindow($hwnd, $hdc, 2) | Out-Null
        $g.ReleaseHdc($hdc)
        $g.Dispose()
        $bmp.Save($OutScreenshot, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        Write-Host "[fixture] Captured screenshot ($($w)x$($h)) -> $OutScreenshot"
    }
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
}

Write-Host "=== mesh3d_ane.log ==="
if (Test-Path $aneLog) { Get-Content $aneLog } else { Write-Host "(none)" }
Write-Host "=== game.log [Mesh3D] lines ==="
if (Test-Path $gameLog) {
    Select-String -Path $gameLog -Pattern 'Mesh3D|startMatch|Final_Destination2|Error|UNCAUGHT' | ForEach-Object { $_.Line }
}

if (-not $rendered3d) {
    Write-Host "[fixture] WARNING: Mesh3DANE [render] OK was NOT observed."
    exit 2
}
Write-Host "[fixture] PASS: Mesh3DANE rendered live inside SSF2!"
exit 0
