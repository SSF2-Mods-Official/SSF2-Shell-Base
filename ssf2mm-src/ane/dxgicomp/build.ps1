# Build both 32-bit (DxgiCompositorANE.dll) and 64-bit (DxgiCompositorANE64.dll) + unpack ANE into shell & test build.
$ErrorActionPreference = "Stop"

$aneSrc = $PSScriptRoot
$root = (Resolve-Path (Join-Path $aneSrc "..\..\..")).Path
$cpp  = Join-Path $aneSrc "src\DxgiCompositorANE.cpp"
$outDir = Join-Path $aneSrc "bin"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) { throw "vswhere.exe not found" }
$vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vsPath) { throw "Visual Studio C++ tools not found" }

function Build-Arch($arch, $vcvars, $dllName) {
    $dllPath = Join-Path $outDir $dllName
    $objPath = Join-Path $outDir "$arch.obj"
    $bat = Join-Path $vsPath "VC\Auxiliary\Build\$vcvars"
    Write-Host "[dxgicomp-ane] compiling $dllName ($arch)..."
    $cmd = "`"$bat`" >nul && cl /nologo /std:c++20 /EHsc /O2 /MT /LD /Fo`"$objPath`" `"$cpp`" /Fe`"$dllPath`" /link /OPT:REF /OPT:ICF"
    cmd /c $cmd
    if ($LASTEXITCODE -ne 0) { throw "cl.exe failed for $arch (exit $LASTEXITCODE)" }
    Write-Host "[dxgicomp-ane] OK $dllPath ($((Get-Item $dllPath).Length) bytes)"
}

Build-Arch "x86" "vcvars32.bat" "DxgiCompositorANE.dll"
Build-Arch "x64" "vcvars64.bat" "DxgiCompositorANE64.dll"

$n2fRoot = Join-Path (Split-Path -Parent $root) "Next2Flash"
if (-not (Test-Path $n2fRoot)) { $n2fRoot = Join-Path $env:USERPROFILE "Documents\GitHub\Next2Flash" }
$acompc = Join-Path $n2fRoot "toolchain\aflex_lite\bin\acompc.bat"
$as3Dir = Join-Path $aneSrc "as3"
$swcOut = Join-Path $outDir "DxgiCompositor.swc"
$swcUnpacked = Join-Path $outDir "swc_unpacked"
Write-Host "[dxgicomp-ane] compiling DxgiCompositor.swc..."
& $acompc -source-path $as3Dir -include-classes com.masterwex.ane.dxgicomp.DxgiCompositor -output $swcOut -swf-version=40
if ($LASTEXITCODE -ne 0) { throw "acompc failed (exit $LASTEXITCODE)" }
if (Test-Path $swcUnpacked) { Remove-Item -LiteralPath $swcUnpacked -Recurse -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory($swcOut, $swcUnpacked)

$extId = "com.masterwex.ane.dxgicomp"
$targets = @(
    (Join-Path $root "shell\META-INF\AIR\extensions\$extId"),
    "c:\Users\glwex\Documents\GitHub\SSF2 Mod Manager Test Build\SSF2 Shell\META-INF\AIR\extensions\$extId"
)
. (Join-Path $root "tools\play-out.ps1")
if (Test-Path $PlayOut) {
    $targets += (Join-Path $PlayOut "META-INF\AIR\extensions\$extId")
}

$extXml = @"
<extension xmlns="http://ns.adobe.com/air/extension/4.0">
  <id>$extId</id>
  <versionNumber>1.0.0</versionNumber>
  <platforms>
    <platform name="Windows-x86">
      <applicationDeployment>
        <nativeLibrary>DxgiCompositorANE.dll</nativeLibrary>
        <initializer>FREExtensionInitializer</initializer>
        <finalizer>FREExtensionFinalizer</finalizer>
      </applicationDeployment>
    </platform>
    <platform name="Windows-x86-64">
      <applicationDeployment>
        <nativeLibrary>DxgiCompositorANE64.dll</nativeLibrary>
        <initializer>FREExtensionInitializer</initializer>
        <finalizer>FREExtensionFinalizer</finalizer>
      </applicationDeployment>
    </platform>
  </platforms>
</extension>
"@

foreach ($dst in $targets) {
    $x86Dir = Join-Path $dst "META-INF\ANE\Windows-x86"
    $x64Dir = Join-Path $dst "META-INF\ANE\Windows-x86-64"
    New-Item -ItemType Directory -Force -Path $x86Dir, $x64Dir | Out-Null

    Set-Content -Encoding UTF8 -LiteralPath (Join-Path $dst "META-INF\ANE\extension.xml") -Value $extXml
    Copy-Item -LiteralPath (Join-Path $outDir "DxgiCompositorANE.dll")   -Destination (Join-Path $x86Dir "DxgiCompositorANE.dll")   -Force
    Copy-Item -LiteralPath (Join-Path $outDir "DxgiCompositorANE64.dll") -Destination (Join-Path $x64Dir "DxgiCompositorANE64.dll") -Force

    Copy-Item -LiteralPath (Join-Path $swcUnpacked "catalog.xml") -Destination (Join-Path $dst "catalog.xml") -Force
    Copy-Item -LiteralPath (Join-Path $swcUnpacked "library.swf") -Destination (Join-Path $dst "library.swf") -Force
    Copy-Item -LiteralPath (Join-Path $swcUnpacked "library.swf") -Destination (Join-Path $x86Dir "library.swf") -Force
    Copy-Item -LiteralPath (Join-Path $swcUnpacked "library.swf") -Destination (Join-Path $x64Dir "library.swf") -Force
    Write-Host "[dxgicomp-ane] installed -> $dst"
}
