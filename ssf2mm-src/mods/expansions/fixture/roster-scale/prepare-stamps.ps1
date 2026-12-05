# Build stamps/scale0000.png .. scale0999.png from real expansion assets/select.png.
# Cycles the real set and tints each copy so every file is a distinct PNG on disk.
param(
    [int]$N = 1000,
    [int]$Size = 42,
    [string]$CharacterRoot = $env:SSF2_CHARACTER_ROOT
)
$ErrorActionPreference = "Stop"
if (-not $CharacterRoot) { Write-Host "skip: SSF2_CHARACTER_ROOT unset"; exit 0 }
$here = $PSScriptRoot
$out = Join-Path $here "stamps"
Add-Type -AssemblyName System.Drawing

$sources = @(Get-ChildItem -LiteralPath $CharacterRoot -Recurse -Filter "select.png" -File -ErrorAction SilentlyContinue)
if ($sources.Count -lt 1) {
    throw "No select.png under $CharacterRoot"
}

$need = $false
if (-not (Test-Path -LiteralPath $out)) {
    $need = $true
} else {
    $have = @(Get-ChildItem -LiteralPath $out -Filter "scale*.png" -File).Count
    if ($have -ne $N) { $need = $true }
}
if (-not $need) {
    Write-Host "[roster_scale_css] stamps ready n=$N from $($sources.Count) real select.png"
    exit 0
}

New-Item -ItemType Directory -Force -Path $out | Out-Null
Get-ChildItem -LiteralPath $out -Filter "scale*.png" -File -ErrorAction SilentlyContinue | Remove-Item -Force

Write-Host "[roster_scale_css] baking $N distinct PNGs from $($sources.Count) real select.png (size=${Size}x${Size})"
$loaded = @{}
for ($i = 0; $i -lt $N; $i++) {
    $src = $sources[$i % $sources.Count]
    $key = $src.FullName
    if (-not $loaded.ContainsKey($key)) {
        $loaded[$key] = [System.Drawing.Image]::FromFile($key)
    }
    $base = $loaded[$key]
    $bmp = New-Object System.Drawing.Bitmap $Size, $Size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.DrawImage($base, 0, 0, $Size, $Size)
    # Unique corner so each of the 1000 files differs (cycles real select art).
    $mark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(
        255, [byte]($i % 256), [byte](($i / 256) % 256), [byte](($i * 3) % 256)))
    $g.FillRectangle($mark, $Size - 4, $Size - 4, 4, 4)
    $mark.Dispose()
    $g.Dispose()

    $name = ("scale{0:D4}.png" -f $i)
    $path = Join-Path $out $name
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    if (($i + 1) % 200 -eq 0) {
        Write-Host "[roster_scale_css] stamps $($i + 1)/$N"
    }
}
foreach ($img in $loaded.Values) { $img.Dispose() }
Write-Host "[roster_scale_css] stamps baked n=$N dir=$out"
