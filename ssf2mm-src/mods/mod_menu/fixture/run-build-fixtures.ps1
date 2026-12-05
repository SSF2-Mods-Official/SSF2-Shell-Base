$ErrorActionPreference = "Stop"
$sdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
$here = $PSScriptRoot
$src = Join-Path (Split-Path $here -Parent) "src"
$out = Join-Path $here "HubRowFixture.swf"
Set-Location $sdk
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$src" "-output=$out" (Join-Path $here "HubRowFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$mods = Split-Path (Split-Path $here -Parent) -Parent
$padLib = Join-Path $here "pad-src"
$padShared = Join-Path $padLib "_shared"
New-Item -ItemType Directory -Force -Path $padShared | Out-Null
Copy-Item -LiteralPath (Join-Path $mods "_shared\OptionsPad.as") -Destination (Join-Path $padShared "OptionsPad.as") -Force
$padOut = Join-Path $here "OptionsPadFixture.swf"
java -jar (Join-Path $sdk "lib\mxmlc.jar") +flexlib=frameworks "-load-config+=$sdk\frameworks\air-config.xml" "-source-path=$padLib" "-output=$padOut" (Join-Path $here "OptionsPadFixture.as")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$adl = "C:\Program Files\Adobe\Adobe Animate CC 2019\AIR30.0\bin\adl.exe"
& $adl -nodebug (Join-Path $here "HubRowFixture-app.xml") $here
$resultPath = Join-Path $env:APPDATA "HubRowFixture\Local Store\hub-row-fixture.txt"
$result = ""
if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
Write-Output "fixture $result"
if ($result -ne "OK") { exit 1 }
& $adl -nodebug (Join-Path $here "OptionsPadFixture-app.xml") $here
$padPath = Join-Path $env:APPDATA "OptionsPadFixture\Local Store\options-pad-fixture.txt"
$pad = ""
if (Test-Path -LiteralPath $padPath) { $pad = (Get-Content -LiteralPath $padPath -Raw).Trim() }
Write-Output "pad-fixture $pad"
if ($pad -eq "OK") { exit 0 }
exit 1
