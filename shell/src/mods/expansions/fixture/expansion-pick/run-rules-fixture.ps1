# AIR regression: ExpansionPickReadyRules — stock must not arm; pack must; waiter once.
param(
    [string]$AirSdk = $env:SSF2_AIR_SDK,
    [string]$RuntimeRoot = ""
)
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
$modRoot = (Resolve-Path (Join-Path $here "..\..")).Path
$srcPath = Join-Path $modRoot "src"
$rulesSrc = Join-Path $srcPath "com\mcleodgaming\ssf2\util\ExpansionPickReadyRules.as"
if (-not $AirSdk -or -not (Test-Path $AirSdk)) {
    $AirSdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
}
if (-not $RuntimeRoot) {
    $RuntimeRoot = "C:\Users\glwex\Documents\GitHub\SSF2 Shell Base\Build"
}
$mxmlc = Join-Path $AirSdk "bin\mxmlc.bat"
$adl = Join-Path $AirSdk "bin\adl.exe"
$airCfg = Join-Path $AirSdk "frameworks\air-config.xml"
$resultPath = Join-Path $env:APPDATA "ExpansionPickRulesFixture\Local Store\expansion-pick-rules.txt"

Push-Location $here
try {
    if (Test-Path $resultPath) { Remove-Item $resultPath -Force }
    if (-not (Test-Path $rulesSrc)) { throw "missing $rulesSrc" }

    Write-Host "[pick_rules] compile src=$srcPath"
    & $mxmlc "-load-config+=$airCfg" "-output" "ExpansionPickRulesFixture.swf" "-warnings=false" "-swf-version=40" `
        "-source-path+=$srcPath" "ExpansionPickRulesFixture.as"
    if ($LASTEXITCODE -ne 0) { throw "mxmlc failed" }

    @(
        '<?xml version="1.0" encoding="utf-8" ?>',
        '<application xmlns="http://ns.adobe.com/air/application/29.0">',
        '  <id>ExpansionPickRulesFixture</id>',
        '  <filename>ExpansionPickRulesFixture</filename>',
        '  <name>ExpansionPickRulesFixture</name>',
        '  <versionNumber>1.0.0</versionNumber>',
        '  <initialWindow>',
        '    <content>ExpansionPickRulesFixture.swf</content>',
        '    <visible>false</visible>',
        '  </initialWindow>',
        '</application>'
    ) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "ExpansionPickRulesFixture-app.xml")

    Write-Host "[pick_rules] adl -runtime $RuntimeRoot"
    & $adl -runtime $RuntimeRoot -nodebug (Join-Path $here "ExpansionPickRulesFixture-app.xml") $here
    $code = $LASTEXITCODE
    if (Test-Path $resultPath) {
        Get-Content $resultPath | ForEach-Object { Write-Host "fixture $_" }
        $last = @(Get-Content $resultPath)[-1].Trim()
        if ($last -eq "OK") {
            Write-Host "[pick_rules] PASS"
            exit 0
        }
        Write-Host "[pick_rules] FAIL result=$last"
        exit 1
    }
    Write-Host "[pick_rules] FAIL no result file adlExit=$code"
    exit 1
}
finally {
    Pop-Location
}
