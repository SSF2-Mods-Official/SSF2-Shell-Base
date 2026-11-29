# AIR CSS paint fixture: N=1000 index resolve + chip attach under 8ms UI pump.
# Samples ADL Process.Responding while running. Does NOT launch SSF2 Play/CSS.
param(
    [string]$AirSdk = $env:SSF2_AIR_SDK,
    [string]$RuntimeRoot = ""
)
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
if (-not $AirSdk -or -not (Test-Path $AirSdk)) {
    $AirSdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
}
if (-not $RuntimeRoot) {
    $RuntimeRoot = "C:\Users\glwex\Documents\GitHub\SSF2 Shell Base\Build"
}
if (-not (Test-Path (Join-Path $AirSdk "bin\adl.exe"))) {
    throw "AIR SDK not found at $AirSdk (set SSF2_AIR_SDK)"
}
if (-not (Test-Path (Join-Path $RuntimeRoot "Adobe AIR"))) {
    throw "AIR runtime root missing Adobe AIR at $RuntimeRoot"
}
$mxmlc = Join-Path $AirSdk "bin\mxmlc.bat"
$adl = Join-Path $AirSdk "bin\adl.exe"
$airCfg = Join-Path $AirSdk "frameworks\air-config.xml"
$resultPath = Join-Path $env:APPDATA "RosterScaleCssFixture\Local Store\roster-scale-css-fixture.txt"
$probeLog = Join-Path $here "responding-probe.log"

Push-Location $here
try {
    if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }
    if (Test-Path -LiteralPath $probeLog) { Remove-Item -LiteralPath $probeLog -Force }

    & (Join-Path $here "prepare-stamps.ps1")
    if ($LASTEXITCODE -ne 0) { throw "prepare-stamps failed" }

    Write-Host "[roster_scale_css] compile"
    & $mxmlc "-load-config+=$airCfg" "-output" "RosterScaleCssFixture.swf" "-warnings=false" "-swf-version=40" "RosterScaleCssFixture.as"
    if ($LASTEXITCODE -ne 0) { throw "mxmlc failed exit=$LASTEXITCODE" }

    @(
        '<?xml version="1.0" encoding="utf-8" ?>',
        '<application xmlns="http://ns.adobe.com/air/application/29.0">',
        '  <id>RosterScaleCssFixture</id>',
        '  <filename>RosterScaleCssFixture</filename>',
        '  <name>RosterScaleCssFixture</name>',
        '  <versionNumber>1.0.0</versionNumber>',
        '  <initialWindow>',
        '    <content>RosterScaleCssFixture.swf</content>',
        '    <visible>false</visible>',
        '  </initialWindow>',
        '</application>'
    ) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "RosterScaleCssFixture-app.xml")

    Write-Host "[roster_scale_css] adl -runtime $RuntimeRoot"
    # Foreground adl (Start-Process mishandles -runtime on PS5). Parallel Responding sampler.
    $sampler = Start-Job -ScriptBlock {
        param($name)
        $nr = 0; $n = 0; $streak = 0; $maxStreak = 0
        $deadline = (Get-Date).AddSeconds(55)
        # Skip process birth; ADL often reports !Responding for one tick while loading.
        Start-Sleep -Milliseconds 200
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 50
            $p = Get-Process -Name $name -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $p) {
                if ($n -gt 0) { break }
                continue
            }
            try {
                $p.Refresh()
                if ($p.HasExited) { break }
                $n++
                if (-not $p.Responding) {
                    $nr++
                    $streak++
                    if ($streak -gt $maxStreak) { $maxStreak = $streak }
                } else {
                    $streak = 0
                }
            } catch {}
        }
        return @{ nrHits = $nr; samples = $n; maxStreak = $maxStreak }
    } -ArgumentList "adl"

    & $adl -runtime $RuntimeRoot -nodebug (Join-Path $here "RosterScaleCssFixture-app.xml") $here
    $adlExit = $LASTEXITCODE
    $samp = Receive-Job $sampler -Wait -AutoRemoveJob
    $nrHits = [int]$samp.nrHits
    $samples = [int]$samp.samples
    $maxStreak = [int]$samp.maxStreak
    "nrHits=$nrHits samples=$samples maxStreak=$maxStreak adlExit=$adlExit" | Set-Content $probeLog
    Write-Host "[roster_scale_css] responding nrHits=$nrHits/$samples maxStreak=$maxStreak adlExit=$adlExit"

    $lines = @()
    if (Test-Path -LiteralPath $resultPath) {
        $lines = @(Get-Content -LiteralPath $resultPath)
    }
    $lines | ForEach-Object { Write-Host "fixture $_" }

    # Fail only on a sustained Not Responding streak (single startup tick is noise).
    if ($maxStreak -ge 3) {
        Write-Host "[roster_scale_css] FAIL Process.Responding streak=$maxStreak"
        exit 1
    }
    if ($lines.Count -lt 1 -or $lines[-1].Trim() -ne "OK") {
        Write-Host "[roster_scale_css] FAIL fixture result"
        exit 1
    }
    Write-Host "[roster_scale_css] PASS"
    exit 0
}
finally {
    Pop-Location
}
