param(
    [string]$AndroidNdk = $(if ($env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME } elseif ($env:ANDROID_NDK_ROOT) { $env:ANDROID_NDK_ROOT } else { $env:ANDROID_NDK }),
    [ValidateSet("arm64-v8a","armeabi-v7a","x86_64","x86")]
    [string[]]$Abi = @("arm64-v8a"),
    [int]$ApiLevel = 24,
    [string]$NinjaPath = "",
    [string]$FlutterJniLibsDir = "",
    [switch]$Wheel,
    [string]$PythonBin = "python",
    [int]$Jobs = [Environment]::ProcessorCount
)
. "$PSScriptRoot\cmake\native.ps1"
if (-not $AndroidNdk) { throw "Set ANDROID_NDK_HOME or pass -AndroidNdk <path>." }
$toolchain = Join-Path $AndroidNdk "build\cmake\android.toolchain.cmake"
if (-not (Test-Path -LiteralPath $toolchain)) { throw "Missing $toolchain" }
foreach ($arch in $Abi) {
    $options = @("-G","Ninja","-DCMAKE_TOOLCHAIN_FILE=$toolchain","-DANDROID_ABI=$arch",
                 "-DANDROID_PLATFORM=android-$ApiLevel","-DANDROID_STL=c++_static")
    if ($NinjaPath) { $options += "-DCMAKE_MAKE_PROGRAM=$NinjaPath" }
    Build-HeifRuntime -Platform "android-$arch" -Options $options -Jobs $Jobs
    if ($Wheel) {
        $plat = "android_${ApiLevel}_$($arch -replace '-', '_')"
        Publish-HeifPython -Stage "$root\build\native\android-$arch\stage" -Target "android-$arch" -PlatName $plat -PythonBin $PythonBin -BuildWheel $true
    }
    if ($FlutterJniLibsDir) {
        $dest = Join-Path $FlutterJniLibsDir $arch
        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        foreach ($file in "libheif.so","libde265.so") {
            Copy-Item -LiteralPath "$root\build\native\android-$arch\stage\lib\$file" -Destination $dest -Force
        }
    }
}
