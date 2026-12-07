$devTools = $env:SSF2_DEV_TOOLS
if (-not $devTools) { throw "Set SSF2_DEV_TOOLS to the shell-dev tools folder." }
. (Join-Path $devTools "_toolchain.ps1")
$java = Require-Ssf2Java
$sdk = Require-Ssf2AirSdk
$jar = Require-Ssf2AsconfigcJar
$here = $PSScriptRoot
Push-Location $here
try {
	& $java -jar $jar --sdk $sdk --project (Join-Path $here "stage-select-rules-asconfig.json")
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	# asconfigc rewrites the descriptor with an unsubstituted APPLICATIONVERSION.
	@"
<?xml version="1.0" encoding="utf-8" ?>
<application xmlns="http://ns.adobe.com/air/application/32.0">
  <id>StageSelectRulesFixture</id>
  <filename>StageSelectRulesFixture</filename>
  <name>StageSelectRulesFixture</name>
  <versionNumber>1.0.0</versionNumber>
  <initialWindow>
    <content>StageSelectRulesFixture.swf</content>
    <visible>true</visible>
  </initialWindow>
</application>
"@ | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "StageSelectRulesFixture-app.xml")
	$resultPath = Join-Path $env:APPDATA "StageSelectRulesFixture\Local Store\stage-select-rules-fixture.txt"
	if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }
	$adl = Join-Path $sdk "bin\adl.exe"
	& $adl -nodebug (Join-Path $here "StageSelectRulesFixture-app.xml") $here
	$result = ""
	if (Test-Path -LiteralPath $resultPath) { $result = (Get-Content -LiteralPath $resultPath -Raw).Trim() }
	Write-Output "fixture $result"
	if ($result -eq "OK") { exit 0 }
	exit 1
}
finally {
	Pop-Location
}
