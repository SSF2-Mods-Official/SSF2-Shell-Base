$ErrorActionPreference = "Stop"
$sdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
$here = $PSScriptRoot
$src = Join-Path (Split-Path $here -Parent) "src"
$out = Join-Path $here "HubRowFixture.swf"
Set-Location $sdk
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$src" "-output=$out" (Join-Path $here "HubRowFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$adl = "C:\Program Files\Adobe\Adobe Animate CC 2019\AIR30.0\bin\adl.exe"
& $adl -nodebug (Join-Path $here "HubRowFixture-app.xml") $here
$resultPath = Join-Path $env:APPDATA "HubRowFixture\Local Store\hub-row-fixture.txt"
$result = ""
if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
Write-Output "fixture $result"
if ($result -eq "OK") { exit 0 }
exit 1
