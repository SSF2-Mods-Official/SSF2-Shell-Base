# AIR fullscreen first-toggle fixture.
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
$resultPath = Join-Path $env:APPDATA "FullscreenFirstToggleFixture\Local Store\fullscreen-first-toggle-fixture.txt"
$srcPath = (Resolve-Path (Join-Path $here "..\src")).Path

Push-Location $here
try {
    if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }

    Write-Host "[fullscreen_first] compile"
    & $mxmlc "-load-config+=$airCfg" "-output" "FullscreenFirstToggleFixture.swf" "-warnings=false" "-swf-version=40" `
        "-source-path+=$srcPath" "FullscreenFirstToggleFixture.as"
    if ($LASTEXITCODE -ne 0) { throw "mxmlc failed exit=$LASTEXITCODE" }

    @(
        '<?xml version="1.0" encoding="utf-8" ?>',
        '<application xmlns="http://ns.adobe.com/air/application/29.0">',
        '  <id>FullscreenFirstToggleFixture</id>',
        '  <filename>FullscreenFirstToggleFixture</filename>',
        '  <name>FullscreenFirstToggleFixture</name>',
        '  <versionNumber>1.0.0</versionNumber>',
        '  <initialWindow>',
        '    <content>FullscreenFirstToggleFixture.swf</content>',
        '    <visible>false</visible>',
        '  </initialWindow>',
        '</application>'
    ) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "FullscreenFirstToggleFixture-app.xml")

    Write-Host "[fullscreen_first] adl -runtime $RuntimeRoot"
    & $adl -runtime $RuntimeRoot -nodebug (Join-Path $here "FullscreenFirstToggleFixture-app.xml") $here
    $code = $LASTEXITCODE
    if (Test-Path -LiteralPath $resultPath) {
        Get-Content -LiteralPath $resultPath | ForEach-Object { Write-Host "fixture $_" }
        $last = @(Get-Content -LiteralPath $resultPath)[-1].Trim()
        if ($last -eq "OK") {
            Write-Host "[fullscreen_first] PASS"
            exit 0
        }
        Write-Host "[fullscreen_first] FAIL result=$last"
        exit 1
    }
    Write-Host "[fullscreen_first] FAIL no result adlExit=$code"
    exit 1
}
finally {
    Pop-Location
}
