param(
	[string]$Vanilla = "C:\Program Files (x86)\Super Smash Flash 2 Beta",
	[string]$Next2Flash = (Join-Path (Split-Path -Parent $PSScriptRoot) "Next2Flash"),
	[string]$Out = ""
)
$ErrorActionPreference = "Stop"

foreach ($procName in @("SSF2", "SSF2ModManager", "adl")) {
	$procs = @(Get-Process -Name $procName -ErrorAction SilentlyContinue)
	if ($procs.Count -gt 0) {
		Write-Host "[build] stopping $procName ($($procs.Count))..."
		foreach ($p in $procs) {
			try { [void]$p.CloseMainWindow() } catch {}
		}
		foreach ($p in $procs) {
			try {
				if (-not $p.HasExited -and -not $p.WaitForExit(2000)) {
					$p.Kill()
					[void]$p.WaitForExit(3000)
				}
			} catch {}
		}
	}
}

$pyArgs = @("$PSScriptRoot\tools\shellbase.py", "build", "--vanilla", $Vanilla, "--n2f", $Next2Flash)
if ($Out) { $pyArgs += @("--out", $Out) }
python @pyArgs
exit $LASTEXITCODE
