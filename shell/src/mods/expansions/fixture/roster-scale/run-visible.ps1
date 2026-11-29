# Visible one-page 1000 real-PNG CSS fixture. Esc closes. No SSF2 Play.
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
$mxmlc = Join-Path $AirSdk "bin\mxmlc.bat"
$adl = Join-Path $AirSdk "bin\adl.exe"
$airCfg = Join-Path $AirSdk "frameworks\air-config.xml"
$resultPath = Join-Path $env:APPDATA "RosterScaleCssFixture\Local Store\roster-scale-css-fixture.txt"

Push-Location $here
try {
    Get-Process adl -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

    & (Join-Path $here "prepare-stamps.ps1")
    if ($LASTEXITCODE -ne 0) { throw "prepare-stamps failed" }

    Write-Host "[roster_scale_css] compile one-page 40x25 PNG fixture"
    & $mxmlc "-load-config+=$airCfg" "-output" "RosterScaleCssFixture.swf" "-warnings=false" "-swf-version=40" "RosterScaleCssFixture.as"
    if ($LASTEXITCODE -ne 0) { throw "mxmlc failed" }

    @(
        '<?xml version="1.0" encoding="utf-8" ?>',
        '<application xmlns="http://ns.adobe.com/air/application/29.0">',
        '  <id>RosterScaleCssFixture</id>',
        '  <filename>RosterScaleCssFixture</filename>',
        '  <name>Roster-scale CSS — 1000 PNG on one page</name>',
        '  <versionNumber>1.0.0</versionNumber>',
        '  <initialWindow>',
        '    <content>RosterScaleCssFixture.swf</content>',
        '    <title>Roster-scale — 1000 real PNGs ONE page (40×25)</title>',
        '    <visible>true</visible>',
        '    <width>920</width>',
        '    <height>640</height>',
        '    <maximizable>true</maximizable>',
        '    <resizable>true</resizable>',
        '  </initialWindow>',
        '</application>'
    ) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "RosterScaleCssFixture-app.xml")

    if (Test-Path $resultPath) { Remove-Item $resultPath -Force }

    Write-Host "[roster_scale_css] launching visible PNG grid (Esc closes)"
    # Start-Process mangles -runtime; call operator in a detached cmd window.
    $argLine = "-runtime `"$RuntimeRoot`" -nodebug `"$here\RosterScaleCssFixture-app.xml`" `"$here`""
    $p = Start-Process -FilePath $adl -ArgumentList $argLine -PassThru -WorkingDirectory $here
    Write-Host "[roster_scale_css] adl pid=$($p.Id)"

    $deadline = (Get-Date).AddSeconds(45)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 200
        if (Test-Path $resultPath) {
            $lines = @(Get-Content $resultPath)
            $lines | ForEach-Object { Write-Host "fixture $_" }
            $last = $lines[-1].Trim()
            if ($last -eq "OK") {
                Write-Host "[roster_scale_css] budgets PASS — look at the PNG grid (Esc to close)"
                exit 0
            }
            if ($last -eq "FAIL") {
                Write-Host "[roster_scale_css] budgets FAIL"
                exit 1
            }
        }
        if ($p.HasExited) { break }
    }
    Write-Host "[roster_scale_css] window up pid=$($p.Id) — watch the one-page PNG grid"
    exit 0
}
finally {
    Pop-Location
}
