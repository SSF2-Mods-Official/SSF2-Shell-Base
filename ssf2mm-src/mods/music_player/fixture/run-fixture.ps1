# MusicCacheFilter fixture. Prints one "fixture OK|FAIL ..." line per check; exit 0 when the last line is OK.
$devTools = $env:SSF2_DEV_TOOLS
if (-not $devTools) { throw "Set SSF2_DEV_TOOLS to the shell-dev tools folder." }
. (Join-Path $devTools "_toolchain.ps1")
$n2f = Get-Next2FlashRoot
$java = $null
$sdk = $null
$jar = $null
try {
	$java = Require-Ssf2Java
	$sdk = Require-Ssf2AirSdk
	$jar = Require-Ssf2AsconfigcJar
} catch {
	if (-not $n2f) { throw }
	$java = Join-Path $n2f "toolchain\jre\bin\java.exe"
	$sdk = Join-Path $n2f "toolchain\aflex_lite"
	$jar = Require-Ssf2AsconfigcJar
}
$adl = Join-Path $sdk "bin\adl.exe"
$releaseAdl = Join-Path $n2f "Next2Flash Release\runtime\resources\toolchain\aflex_lite\bin\adl.exe"
if (Test-Path -LiteralPath $releaseAdl) { $adl = $releaseAdl }
$here = $PSScriptRoot
Push-Location $here
try {
	$resultPath = Join-Path $env:APPDATA "CacheFilterFixture\Local Store\cache-filter-fixture.txt"
	if (Test-Path -LiteralPath $resultPath) { Remove-Item -LiteralPath $resultPath -Force }
	& $java -jar $jar --sdk $sdk --project (Join-Path $here "CacheFilterFixture-asconfig.json")
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	$desc = Join-Path $here "CacheFilterFixture-app.xml"
	$xml = [System.IO.File]::ReadAllText($desc)
	$xml = $xml.Replace("APPLICATIONVERSION", "1.0.0").Replace("APPLICATIONTITLE", "CacheFilterFixture").Replace("APPLICATIONFILENAME", "CacheFilterFixture")
	[System.IO.File]::WriteAllText($desc, $xml)
	& $adl -nodebug $desc $here
	$lines = @()
	if (Test-Path -LiteralPath $resultPath) { $lines = @(Get-Content -LiteralPath $resultPath) }
	$lines | ForEach-Object { Write-Output "fixture $_" }
	if ($lines.Count -gt 0 -and $lines[-1].Trim() -eq "OK") { exit 0 }
	exit 1
}
finally {
	Pop-Location
}
