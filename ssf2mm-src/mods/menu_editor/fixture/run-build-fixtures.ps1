$ErrorActionPreference = "Stop"
$sdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
$here = $PSScriptRoot
$src = Join-Path (Split-Path $here -Parent) "src"
$out = Join-Path $here "RosterColsFixture.swf"
Set-Location $sdk
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$src" "-output=$out" (Join-Path $here "RosterColsFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$adl = "C:\Program Files\Adobe\Adobe Animate CC 2019\AIR30.0\bin\adl.exe"
if (-not (Test-Path -LiteralPath $adl)) { $adl = Join-Path $sdk "bin\adl.exe" }
& $adl -nodebug (Join-Path $here "RosterColsFixture-app.xml") $here
$resultPath = Join-Path $env:APPDATA "RosterColsFixture\Local Store\roster-cols-fixture.txt"
$result = ""
if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
Write-Output "fixture $result"
if ($result -ne "OK") { exit 1 }
$out2 = Join-Path $here "CssPagesFixture.swf"
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$src" "-output=$out2" (Join-Path $here "CssPagesFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $adl -nodebug (Join-Path $here "CssPagesFixture-app.xml") $here
$resultPath = Join-Path $env:APPDATA "CssPagesFixture\Local Store\css-pages-fixture.txt"
$result = ""
if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
Write-Output "pages $result"
if ($result -ne "OK") { exit 1 }
$out3 = Join-Path $here "StageSelectRulesFixture.swf"
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$src" "-output=$out3" (Join-Path $here "StageSelectRulesFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$rulesAdl = "C:\aflex_sdk\bin\adl.exe"
if (-not (Test-Path -LiteralPath $rulesAdl)) { $rulesAdl = $adl }
& $rulesAdl -nodebug (Join-Path $here "StageSelectRulesFixture-app.xml") $here
$resultPath = Join-Path $env:APPDATA "StageSelectRulesFixture\Local Store\stage-select-rules-fixture.txt"
$result = ""
if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
Write-Output "stage-select $result"
if ($result -ne "OK") { exit 1 }
