# Build-hook: expansions build runs expansion-pick fixtures (incl. costume apply rules).
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "expansion-pick\run-fixture.ps1")
exit $LASTEXITCODE
