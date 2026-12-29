param(
    [string]$ShellRoot = "c:\Users\glwex\Documents\GitHub\SSF2 Mod Manager Test Build\SSF2 Shell",
    [string]$OutDir = "C:\Users\glwex\.gemini\antigravity\brain\8c008380-e34c-47fd-9c15-31b2f8d61641\dxgi_verify",
    [int]$TimeoutSec = 70
)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$stateDir = Join-Path $ShellRoot "expansions\state"
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
$launchPath = Join-Path $stateDir "launch.json"
$testPath = Join-Path $stateDir "dxgi_test.json"
$gameLog = Join-Path $stateDir "game.log"
$aneLog = Join-Path $env:TEMP "dxgicomp_ane.log"
$exe = Join-Path $ShellRoot "SSF2.exe"

function Run-Pass {
    param(
        [string]$Name,
        [hashtable]$LaunchObj,
        [hashtable]$TestObj
    )
    Write-Host "`n============================================================"
    Write-Host "[dxgicomp-fixture] PASS: $Name"
    Write-Host "============================================================"
    Get-Process -Name "SSF2" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
    if (Test-Path $gameLog) { Remove-Item $gameLog -Force }
    if (Test-Path $aneLog) { Remove-Item $aneLog -Force }

    $utf8NoBom = New-Object Text.UTF8Encoding $false
    [IO.File]::WriteAllText($launchPath, ($LaunchObj | ConvertTo-Json -Depth 6), $utf8NoBom)
    [IO.File]::WriteAllText($testPath, ($TestObj | ConvertTo-Json -Depth 6), $utf8NoBom)

    $proc = Start-Process -FilePath $exe -WorkingDirectory $ShellRoot -PassThru
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $completed = $false

    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec -and -not $proc.HasExited) {
        Start-Sleep -Milliseconds 400
        if (Test-Path $gameLog) {
            $txt = Get-Content $gameLog -Raw -ErrorAction SilentlyContinue
            if ($txt -match "\[DXGI-TEST\] COMPLETE") {
                $completed = $true
                break
            }
        }
    }
    Start-Sleep -Milliseconds 600
    if (-not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    }

    Write-Host "--- game.log [DXGI] lines ($Name) ---"
    if (Test-Path $gameLog) {
        Select-String -Path $gameLog -Pattern '\[DXGI|UNCAUGHT|Error' | ForEach-Object { $_.Line }
    } else {
        Write-Host "(no game.log)"
    }
    Write-Host "--- dxgicomp_ane.log ($Name) ---"
    if (Test-Path $aneLog) {
        Get-Content $aneLog
    } else {
        Write-Host "(no dxgicomp_ane.log)"
    }
    if (-not $completed) {
        Write-Host "[dxgicomp-fixture] WARNING: Pass '$Name' did not hit [DXGI-TEST] COMPLETE within ${TimeoutSec}s."
    }
}

try {
    # PASS 1: Phase 2 — CSS Menu (Windowed + Fullscreen)
    Run-Pass -Name "Phase2_CSS_Menu" -LaunchObj @{
        screen = "css"
        bootIntro = "skip"
    } -TestObj @{
        menuOnly = $true
        menuWaitFrames = 630
        captureMenuPng = (Join-Path $OutDir "01_menu_windowed.png")
        captureMenuFullscreenPng = (Join-Path $OutDir "02_menu_fullscreen.png")
        autoExit = $true
    }

    # PASS 2: Phase 1 — 2D Match (Windowed + Fullscreen + AIR Killer Stress Benchmark)
    Run-Pass -Name "Phase1_2DMatch_And_Stress" -LaunchObj @{
        screen = "css"
        bootIntro = "skip"
        match = @{
            immediate = $true
            stage = "Battlefield"
            players = @(
                @{ character = "mario"; cpu = $true; level = 5 },
                @{ character = "sonic"; cpu = $true; level = 5 }
            )
        }
    } -TestObj @{
        captureMatchWindowedPng = (Join-Path $OutDir "03_match2d_windowed.png")
        captureMatchFullscreenPng = (Join-Path $OutDir "04_match2d_fullscreen.png")
        runStressBenchmark = $true
        captureStressDxgiPng = (Join-Path $OutDir "05_stress_dxgi_panel.png")
        autoExit = $true
    }

    # PASS 3: Phase 1 — 3D Stage Match (Final_Destination2 — Windowed + Fullscreen)
    Run-Pass -Name "Phase1_3DStage_FD2" -LaunchObj @{
        screen = "css"
        bootIntro = "skip"
        match = @{
            immediate = $true
            stage = "Final_Destination2"
            players = @(
                @{ character = "mario"; cpu = $true; level = 5 },
                @{ character = "sonic"; cpu = $true; level = 5 }
            )
        }
    } -TestObj @{
        captureMatchWindowedPng = (Join-Path $OutDir "06_match3d_windowed.png")
        captureMatchFullscreenPng = (Join-Path $OutDir "07_match3d_fullscreen.png")
        runStressBenchmark = $false
        autoExit = $true
    }
}
finally {
    if (Test-Path $launchPath) { Remove-Item $launchPath -Force -ErrorAction SilentlyContinue }
    if (Test-Path $testPath) { Remove-Item $testPath -Force -ErrorAction SilentlyContinue }
    Get-Process -Name "SSF2" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

Write-Host "`n[dxgicomp-fixture] Output files:"
Get-ChildItem $OutDir | Select-Object Name, Length
