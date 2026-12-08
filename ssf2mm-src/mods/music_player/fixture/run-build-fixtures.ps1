# Hook build-mod.ps1 already runs. CacheFilterFixture checks MenuReplay.nextId.
$here = $PSScriptRoot
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "run-fixture.ps1")
exit $LASTEXITCODE
