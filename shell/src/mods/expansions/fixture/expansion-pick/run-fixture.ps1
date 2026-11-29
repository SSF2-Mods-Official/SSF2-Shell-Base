# AIR expansion-pick fixtures: (1) rules gate (2) PA + announcer alias / narrator_expansion.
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
$resultPath = Join-Path $env:APPDATA "ExpansionPickFixture\Local Store\expansion-pick-fixture.txt"

Push-Location $here
try {
    Write-Host "[expansion_pick] rules fixture first"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "run-rules-fixture.ps1") -AirSdk $AirSdk -RuntimeRoot $RuntimeRoot
    if ($LASTEXITCODE -ne 0) { throw "rules fixture failed" }

    if (Test-Path $resultPath) { Remove-Item $resultPath -Force }

    $modRoot = (Resolve-Path (Join-Path $here "..\..")).Path
    $srcPath = Join-Path $modRoot "src"
    Write-Host "[expansion_pick] compile src=$srcPath"
    & $mxmlc "-load-config+=$airCfg" "-output" "ExpansionPickFixture.swf" "-warnings=false" "-swf-version=40" `
        "-source-path+=$srcPath" "ExpansionPickFixture.as"
    if ($LASTEXITCODE -ne 0) { throw "mxmlc failed" }

    @(
        '<?xml version="1.0" encoding="utf-8" ?>',
        '<application xmlns="http://ns.adobe.com/air/application/29.0">',
        '  <id>ExpansionPickFixture</id>',
        '  <filename>ExpansionPickFixture</filename>',
        '  <name>ExpansionPickFixture</name>',
        '  <versionNumber>1.0.0</versionNumber>',
        '  <initialWindow>',
        '    <content>ExpansionPickFixture.swf</content>',
        '    <visible>false</visible>',
        '  </initialWindow>',
        '</application>'
    ) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "ExpansionPickFixture-app.xml")

    Write-Host "[expansion_pick] adl -runtime $RuntimeRoot"
    & $adl -runtime $RuntimeRoot -nodebug (Join-Path $here "ExpansionPickFixture-app.xml") $here
    $code = $LASTEXITCODE
    if (Test-Path $resultPath) {
        Get-Content $resultPath | ForEach-Object { Write-Host "fixture $_" }
        $last = @(Get-Content $resultPath)[-1].Trim()
        if ($last -eq "OK") {
            Write-Host "[expansion_pick] PASS"
            exit 0
        }
        Write-Host "[expansion_pick] FAIL result=$last"
        exit 1
    }
    Write-Host "[expansion_pick] FAIL no result file adlExit=$code"
    exit 1
}
finally {
    Pop-Location
}
