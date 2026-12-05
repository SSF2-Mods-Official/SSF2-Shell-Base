# Same loadBytes call ModHost uses. Result file last line is OK when expansions reaches step=init.
$here = $PSScriptRoot
$root = Resolve-Path (Join-Path $here "..\..\..\..\..")
$java = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\jre\bin\java.exe"
$jar = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\asconfigc\asconfigc.jar"
$sdk = "C:\Users\glwex\Documents\GitHub\Next2Flash\toolchain\aflex_lite"
$adl = "C:\aflex_sdk\bin\adl.exe"
if (-not (Test-Path $adl)) { $adl = Join-Path $sdk "bin\adl.exe" }
Copy-Item -Force (Join-Path $root "shell\data\ssf2mm\expansions.swf") (Join-Path $here "expansions.swf")
Copy-Item -Force (Join-Path $root "shell\data\ssf2mm\camera_background.swf") (Join-Path $here "control.swf")
Copy-Item -Force (Join-Path $root "Build\data\engine\engine1.swf") (Join-Path $here "engine1.swf")
& python (Join-Path $here "make_parent.py")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Push-Location $here
try {
	$resultPath = Join-Path $env:APPDATA "ExpansionsLoadFixture\Local Store\expansions-load-fixture.txt"
	if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }
	& $java -jar $jar --sdk $sdk --project (Join-Path $here "ExpansionsLoadFixture-asconfig.json")
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	$xml = @"
<?xml version="1.0" encoding="utf-8" ?>
<application xmlns="http://ns.adobe.com/air/application/32.0">
	<id>ExpansionsLoadFixture</id>
	<filename>ExpansionsLoadFixture</filename>
	<name>ExpansionsLoadFixture</name>
	<versionNumber>1.0.0</versionNumber>
	<initialWindow>
		<content>ExpansionsLoadFixture.swf</content>
		<visible>false</visible>
	</initialWindow>
</application>
"@
	[System.IO.File]::WriteAllText((Join-Path $here "ExpansionsLoadFixture-app.xml"), $xml.Trim() + "`n")
	& $adl -nodebug (Join-Path $here "ExpansionsLoadFixture-app.xml") $here
	$lines = @()
	if (Test-Path -LiteralPath $resultPath) { $lines = @(Get-Content -LiteralPath $resultPath) }
	$lines | ForEach-Object { Write-Output "fixture $_" }
	if ($lines.Count -gt 0 -and $lines[-1].Trim() -eq "OK") { exit 0 }
	exit 1
}
finally {
	Pop-Location
}
