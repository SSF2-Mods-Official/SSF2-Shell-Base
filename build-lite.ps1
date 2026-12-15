param(
	[string]$Vanilla = "C:\Program Files (x86)\Super Smash Flash 2 Beta",
	[string]$Next2Flash = (Join-Path (Split-Path -Parent $PSScriptRoot) "Next2Flash"),
	[string]$Out = ""
)
if (-not $Out) {
	. (Join-Path $PSScriptRoot "tools\play-out.ps1")
	$Out = $PlayOut
}
$ErrorActionPreference = "Stop"
python "$PSScriptRoot\tools\shellbase.py" lite --vanilla $Vanilla --n2f $Next2Flash --out $Out
exit $LASTEXITCODE
