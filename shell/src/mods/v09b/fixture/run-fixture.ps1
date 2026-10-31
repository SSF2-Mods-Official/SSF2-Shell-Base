# V09bStats, V09bClank, and V09bStage. The result file's last line is OK.
$devTools = $env:SSF2_DEV_TOOLS
if (-not $devTools) { throw "Set SSF2_DEV_TOOLS to the shell-dev tools folder." }
. (Join-Path $devTools "_toolchain.ps1")
$java = Require-Ssf2Java
$sdk = Require-Ssf2AirSdk
$jar = Require-Ssf2AsconfigcJar
$here = $PSScriptRoot
Push-Location $here
try {
	$resultPath = Join-Path $env:APPDATA "V09bFixture\Local Store\v09b-fixture.txt"
	if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }
	& $java -jar $jar --sdk $sdk --project (Join-Path $here "V09bFixture-asconfig.json")
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	# asconfigc replaces the descriptor with its template. Put the real one back before adl.
	@(
		'<?xml version="1.0" encoding="utf-8" ?>',
		'<application xmlns="http://ns.adobe.com/air/application/32.0">',
		'	<id>V09bFixture</id>',
		'	<filename>V09bFixture</filename>',
		'	<name>V09bFixture</name>',
		'	<versionNumber>1.0.0</versionNumber>',
		'	<initialWindow>',
		'		<content>V09bFixture.swf</content>',
		'		<visible>false</visible>',
		'	</initialWindow>',
		'</application>'
	) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $here "V09bFixture-app.xml")
	$adl = Join-Path $sdk "bin\adl.exe"
	& $adl -nodebug (Join-Path $here "V09bFixture-app.xml") $here
	$lines = @()
	if (Test-Path -LiteralPath $resultPath) { $lines = @(Get-Content -LiteralPath $resultPath) }
	$lines | ForEach-Object { Write-Output "fixture $_" }
	if ($lines.Count -gt 0 -and $lines[-1].Trim() -eq "OK") { exit 0 }
	exit 1
}
finally {
	Pop-Location
}
