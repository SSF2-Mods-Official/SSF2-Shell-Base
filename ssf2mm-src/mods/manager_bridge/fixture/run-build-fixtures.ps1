# Build-hook: manager_bridge build runs fullscreen first-toggle fixture.
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "run-fullscreen-fixture.ps1")
exit $LASTEXITCODE
