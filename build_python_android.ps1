# Cross-compile just the HEIF libraries. No target Python headers or libpython required.
param(
    [string]$AndroidNdk = $(if ($env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME } elseif ($env:ANDROID_NDK_ROOT) { $env:ANDROID_NDK_ROOT } else { $env:ANDROID_NDK }),
    [ValidateSet("arm64-v8a","armeabi-v7a","x86_64","x86")]
    [string]$Abi = $(if ($env:ANDROID_ABI) { $env:ANDROID_ABI } else { "arm64-v8a" }),
    [int]$ApiLevel = $(if ($env:ANDROID_API) { $env:ANDROID_API } else { 24 }),
    [ValidateSet("c++_shared","c++_static")]
    [string]$Stl = $(if ($env:ANDROID_STL) { $env:ANDROID_STL } else { "c++_shared" }),
    [string]$NinjaPath = "",
    [bool]$BuildWheel = ($env:BUILD_WHEEL -notin "OFF","0","false"),
    [string]$PlatName = $env:PLAT_NAME,
    [string]$PythonBin = $env:PYTHON_BIN,
    [int]$Jobs = $(if ($env:JOBS) { $env:JOBS } else { [Environment]::ProcessorCount }),
    [switch]$Clean
)
. "$PSScriptRoot\cmake\native.ps1"
if (-not $AndroidNdk) { throw "Set ANDROID_NDK_HOME or pass -AndroidNdk <path>." }
$AndroidNdk = (Resolve-Path -LiteralPath $AndroidNdk).Path
$toolchain = Join-Path $AndroidNdk "build\cmake\android.toolchain.cmake"
if (-not (Test-Path -LiteralPath $toolchain)) { throw "Missing $toolchain" }
if (-not $PlatName) { $PlatName = "android_${ApiLevel}_$($Abi -replace '-', '_')" }
$dir = Join-Path $root "build_android_${Abi}_${ApiLevel}_$Stl"
$options = @("-G","Ninja","-DCMAKE_TOOLCHAIN_FILE=$toolchain","-DANDROID_ABI=$Abi",
             "-DANDROID_PLATFORM=android-$ApiLevel","-DANDROID_STL=$Stl")
if ($NinjaPath) { $options += "-DCMAKE_MAKE_PROGRAM=$NinjaPath" }
Build-HeifRuntime -Platform "android-$Abi" -BuildDir $dir -Options $options -Jobs $Jobs -SkipArchive -Clean:$Clean
Publish-HeifPython -Stage "$dir\stage" -Target "android-$Abi" -PlatName $PlatName -PythonBin $PythonBin -BuildWheel $BuildWheel
