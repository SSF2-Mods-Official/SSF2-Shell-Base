# Build-hook: every palette_maker build runs open-budget fixture (red fails the build).
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "run-costume-open-fixture.ps1")
exit $LASTEXITCODE
