#Requires -Version 5.1
<#
.SYNOPSIS
  Release build of Digisto POS and a runnable Windows x86_64 directory via windeployqt.

.DESCRIPTION
  Builds with MinGW (matching the MantisBase Windows cpp-dev package), copies
  digisto-pos.exe + digisto-mb.dll + libmantisbase.dll into a deploy folder,
  runs windeployqt for Qt/QML deps, copies MinGW runtime DLLs, and zips the
  result under dist/.

  Environment:
    QT_ROOT_DIR       Qt mingw_64 prefix (directory containing bin/qmake.exe)
    MANTISBASE_DIR    Root of the Windows mantisbase_*-windows-cpp-dev package
                      (directory containing cmake/ and libs/). Required unless
                      -MantisBaseDir is passed.
    BUILD_DIR         CMake build directory (default: build/release-windows)
    DIST_DIR          Output directory for the zip (default: dist)
    GITHUB_REF_NAME   Optional git tag used as the application version

.EXAMPLE
  $env:QT_ROOT_DIR = "C:\Qt\6.12.1\mingw_64"
  $env:MANTISBASE_DIR = "C:\deps\mantisbase-windows-cpp-dev"
  .\packaging\make-windows-deploy.ps1
#>
[CmdletBinding()]
param(
    [string]$MantisBaseDir = $env:MANTISBASE_DIR
)

$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$BuildDir = if ($env:BUILD_DIR) { $env:BUILD_DIR } else { Join-Path $Root "build\release-windows" }
$DistDir = if ($env:DIST_DIR) { $env:DIST_DIR } else { Join-Path $Root "dist" }
$DeployDir = Join-Path $BuildDir "deploy"

function Require-Path([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Missing ${Label}: $Path"
    }
}

if (-not $env:QT_ROOT_DIR) {
    throw "QT_ROOT_DIR must point at a Qt mingw_64 prefix (directory that contains bin\qmake.exe)."
}
Require-Path (Join-Path $env:QT_ROOT_DIR "bin\qmake.exe") "qmake"
Require-Path (Join-Path $env:QT_ROOT_DIR "bin\windeployqt.exe") "windeployqt"

if (-not $MantisBaseDir) {
    throw "Pass -MantisBaseDir or set MANTISBASE_DIR to the Windows MantisBase cpp-dev package root."
}
$MantisBaseDir = (Resolve-Path -LiteralPath $MantisBaseDir).Path
$MantisCmake = Join-Path $MantisBaseDir "cmake"
$MantisDll = Join-Path $MantisBaseDir "libs\x86\libmantisbase.dll"
Require-Path (Join-Path $MantisCmake "MantisBaseConfig.cmake") "MantisBase cmake config"
Require-Path $MantisDll "libmantisbase.dll"

$CmakeLists = Join-Path $Root "CMakeLists.txt"
$CmakeVersion = Select-String -Path $CmakeLists -Pattern '^project\(digistoapp VERSION ([0-9][0-9.]*)' |
    ForEach-Object { $_.Matches[0].Groups[1].Value } |
    Select-Object -First 1
if (-not $CmakeVersion) {
    throw "Could not read the project version from CMakeLists.txt."
}

$AppVersion = $CmakeVersion
if ($env:GITHUB_REF_NAME) {
    $TagVersion = $env:GITHUB_REF_NAME.TrimStart("v")
    if ($TagVersion -match '^[0-9]+\.[0-9]+\.[0-9]+([._-][0-9A-Za-z.]+)?$') {
        $AppVersion = $TagVersion
    }
    else {
        Write-Warning "Git tag '$($env:GITHUB_REF_NAME)' is not a version string. Using $CmakeVersion."
    }
}
Write-Host "Application version: $AppVersion"

$Gcc = Get-Command gcc.exe -ErrorAction SilentlyContinue
$Gxx = Get-Command g++.exe -ErrorAction SilentlyContinue
$MingwMake = Get-Command mingw32-make.exe -ErrorAction SilentlyContinue
if (-not $Gcc -or -not $Gxx) {
    throw "MinGW gcc/g++ must be on PATH (MantisBase Windows packages are MinGW-built)."
}

$GeneratorArgs = @()
$Ninja = Get-Command ninja.exe -ErrorAction SilentlyContinue
if ($Ninja) {
    $GeneratorArgs = @("-G", "Ninja")
}
elseif ($MingwMake) {
    $GeneratorArgs = @("-G", "MinGW Makefiles")
}
else {
    throw "Need ninja.exe or mingw32-make.exe on PATH."
}

Write-Host "Configuring Release build in $BuildDir"
& cmake -S $Root -B $BuildDir @GeneratorArgs `
    -DCMAKE_BUILD_TYPE=Release `
    -DCMAKE_PREFIX_PATH="$($env:QT_ROOT_DIR)" `
    -DCMAKE_C_COMPILER="$($Gcc.Source)" `
    -DCMAKE_CXX_COMPILER="$($Gxx.Source)" `
    "-DMantisBase_DIR=$MantisCmake" `
    "-DDIGISTO_VERSION=$AppVersion"
if ($LASTEXITCODE -ne 0) { throw "cmake configure failed." }

& cmake --build $BuildDir --config Release
if ($LASTEXITCODE -ne 0) { throw "cmake build failed." }

$Exe = Join-Path $BuildDir "digisto-pos.exe"
Require-Path $Exe "digisto-pos.exe"

$MbCandidates = @(
    (Join-Path $BuildDir "digisto-mb\digisto-mb.dll"),
    (Join-Path $BuildDir "digisto-mb\libdigisto-mb.dll"),
    (Join-Path $BuildDir "digisto-mb.dll"),
    (Join-Path $BuildDir "libdigisto-mb.dll")
)
$MbDll = $MbCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $MbDll) {
    throw "Could not find digisto-mb.dll under $BuildDir."
}

if (Test-Path -LiteralPath $DeployDir) {
    Remove-Item -LiteralPath $DeployDir -Recurse -Force
}
New-Item -ItemType Directory -Path $DeployDir | Out-Null
New-Item -ItemType Directory -Path $DistDir -Force | Out-Null

Copy-Item -LiteralPath $Exe -Destination (Join-Path $DeployDir "digisto-pos.exe")
Copy-Item -LiteralPath $MbDll -Destination (Join-Path $DeployDir (Split-Path $MbDll -Leaf))
Copy-Item -LiteralPath $MantisDll -Destination (Join-Path $DeployDir "libmantisbase.dll")

$Windeployqt = Join-Path $env:QT_ROOT_DIR "bin\windeployqt.exe"
$QmlDirs = @(
    (Join-Path $Root "ui"),
    (Join-Path $Root "app")
) | Where-Object { Test-Path -LiteralPath $_ }

$DeployArgs = @(
    "--release",
    "--compiler-runtime",
    "--no-translations",
    "--no-opengl-sw"
)
foreach ($dir in $QmlDirs) {
    $DeployArgs += @("--qmldir", $dir)
}
$DeployArgs += (Join-Path $DeployDir "digisto-pos.exe")

Write-Host "Running windeployqt..."
& $Windeployqt @DeployArgs
if ($LASTEXITCODE -ne 0) {
    throw "windeployqt failed with exit code $LASTEXITCODE."
}

# MinGW runtime DLLs next to the binary (windeployqt --compiler-runtime may
# already copy some; force-copy from the toolchain that built the app).
$MingwBin = Split-Path -Parent $Gcc.Source
foreach ($name in @(
        "libgcc_s_seh-1.dll",
        "libstdc++-6.dll",
        "libwinpthread-1.dll"
    )) {
    $src = Join-Path $MingwBin $name
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $DeployDir $name) -Force
    }
}

$Required = @(
    "digisto-pos.exe",
    "libmantisbase.dll",
    "Qt6Core.dll",
    "Qt6Gui.dll",
    "Qt6Qml.dll",
    "Qt6Quick.dll",
    "Qt6Network.dll",
    "Qt6Widgets.dll",
    "Qt6PrintSupport.dll"
)
foreach ($name in $Required) {
    if (-not (Test-Path -LiteralPath (Join-Path $DeployDir $name))) {
        throw "Deploy directory is missing $name."
    }
}
if (-not (Get-ChildItem -LiteralPath $DeployDir -Filter "*digisto-mb*.dll" -File)) {
    throw "Deploy directory is missing digisto-mb.dll."
}

$QmlModules = @(
    "QtQuick\qmldir",
    "QtQuick\Controls\Basic\qmldir",
    "QtQuick\Layouts\qmldir",
    "QtQuick\Dialogs\qmldir",
    "Qt5Compat\GraphicalEffects\qmldir"
)
foreach ($rel in $QmlModules) {
    $found = Get-ChildItem -LiteralPath $DeployDir -Recurse -Filter "qmldir" -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName.Replace("/", "\").EndsWith($rel) } |
        Select-Object -First 1
    if (-not $found) {
        # Fallback: search by leaf path segments under qml/
        $qmlRoot = Join-Path $DeployDir "qml"
        $candidate = Join-Path $qmlRoot $rel
        if (-not (Test-Path -LiteralPath $candidate)) {
            Write-Warning "QML module not found at expected path: $rel (windeployqt layout may still be valid)."
        }
    }
}

$ZipName = "Digisto-POS-$AppVersion-windows-x86_64.zip"
$ZipPath = Join-Path $DistDir $ZipName
Get-ChildItem -LiteralPath $DistDir -Filter "Digisto-POS-*-windows-x86_64.zip" -ErrorAction SilentlyContinue |
    Remove-Item -Force

if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}

Compress-Archive -Path (Join-Path $DeployDir "*") -DestinationPath $ZipPath -Force
Write-Host "Deploy directory: $DeployDir"
Write-Host "Zip: $ZipPath"
