# Sync engine2 patch sources into every patches/vanilla/<sha>/ tree.
# Dry-run: .\tools\sync-vanilla-patches.ps1
# Apply:   .\tools\sync-vanilla-patches.ps1 -Apply
# Filter:  .\tools\sync-vanilla-patches.ps1 -Apply -Files ResourceManager.as.patch,Character.as.patch

param(
    [switch]$Apply,
    [string[]]$Files = @()
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$enginePatches = Join-Path $root "patches\engine2\patches"
$engineAdded = Join-Path $root "patches\engine2\added"
$vanillaRoot = Join-Path $root "patches\vanilla"

if (-not (Test-Path $vanillaRoot)) {
    Write-Error "Missing $vanillaRoot"
}

$shas = @(Get-ChildItem -Path $vanillaRoot -Directory | ForEach-Object { $_.Name })
if ($shas.Count -lt 1) {
    Write-Error "No vanilla sha folders under $vanillaRoot"
}

function Should-SyncFile([string]$rel) {
    if ($Files.Count -lt 1) { return $true }
    $leaf = Split-Path -Leaf $rel
    foreach ($f in $Files) {
        if ($rel -like "*$f*" -or $leaf -eq $f) { return $true }
    }
    return $false
}

$planned = @()
foreach ($sha in $shas) {
  $destPatches = Join-Path $vanillaRoot "$sha\patches"
  $destAdded = Join-Path $vanillaRoot "$sha\added"
  if (Test-Path $enginePatches) {
    Get-ChildItem -Path $enginePatches -Recurse -File | ForEach-Object {
      $rel = $_.FullName.Substring($enginePatches.Length).TrimStart("\", "/")
      if (-not (Should-SyncFile $rel)) { return }
      $planned += [pscustomobject]@{ Sha = $sha; Kind = "patch"; Rel = $rel; Src = $_.FullName; Dst = Join-Path $destPatches $rel }
    }
  }
  if (Test-Path $engineAdded) {
    Get-ChildItem -Path $engineAdded -Recurse -File | ForEach-Object {
      $rel = $_.FullName.Substring($engineAdded.Length).TrimStart("\", "/")
      if (-not (Should-SyncFile $rel)) { return }
      $planned += [pscustomobject]@{ Sha = $sha; Kind = "added"; Rel = $rel; Src = $_.FullName; Dst = Join-Path $destAdded $rel }
    }
  }
}

if ($planned.Count -lt 1) {
    Write-Host "Nothing to sync."
    exit 0
}

$changed = 0
foreach ($item in $planned) {
  $dstDir = Split-Path -Parent $item.Dst
  $would = $true
  if (Test-Path $item.Dst) {
    $srcHash = (Get-FileHash $item.Src -Algorithm SHA256).Hash
    $dstHash = (Get-FileHash $item.Dst -Algorithm SHA256).Hash
    $would = ($srcHash -ne $dstHash)
  }
  if (-not $would) { continue }
  $changed++
  $mode = if ($Apply) { "COPY" } else { "WOULD COPY" }
  Write-Host "$mode [$($item.Sha)] $($item.Kind)/$($item.Rel)"
  if ($Apply) {
    New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
    Copy-Item -Force -Path $item.Src -Destination $item.Dst
  }
}

if (-not $Apply) {
  Write-Host "Dry-run: $changed file(s) differ. Re-run with -Apply to copy."
} else {
  Write-Host "Applied: $changed file(s) copied."
}