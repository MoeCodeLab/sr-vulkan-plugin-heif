# Shared entry point for native runtime archives. No Python is required.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$cmakeBin = $env:CMAKE_EXECUTABLE
if (-not $cmakeBin) {
    $found = Get-Command cmake -ErrorAction SilentlyContinue
    if ($found) { $cmakeBin = $found.Source }
}
if (-not $cmakeBin) {
    foreach ($edition in 'Professional','Community','Enterprise','BuildTools') {
        $tools = "C:\Program Files\Microsoft Visual Studio\2022\$edition\Common7\IDE\CommonExtensions\Microsoft\CMake"
        if (Test-Path -LiteralPath "$tools\CMake\bin\cmake.exe") {
            $cmakeBin = "$tools\CMake\bin\cmake.exe"
            $env:PATH = "$tools\Ninja;$env:PATH"
            break
        }
    }
}
if (-not $cmakeBin) { $cmakeBin = "C:\Program Files\CMake\bin\cmake.exe" }

function Invoke-HeifCMake {
    & $cmakeBin @args
    if ($LASTEXITCODE -ne 0) { throw "CMake failed ($LASTEXITCODE): $args" }
}

function Get-HeifWindowsArchitectures([string]$Arch) {
    if ($Arch -eq "all") { return "x64", "arm64" }
    return $Arch.ToLowerInvariant()
}

function Build-HeifRuntime {
    param(
        [string]$Platform, [string[]]$Options, [int]$Jobs,
        [string]$BuildDir, [switch]$SkipArchive, [switch]$Clean
    )
    $dir = if ($BuildDir) { $BuildDir } else { Join-Path $root "build\native\$Platform" }
    Invoke-HeifCMake -S $root -B $dir "-DCMAKE_BUILD_TYPE=Release" "-DSR_HEIF_NATIVE=ON" @Options
    $flags = @()
    if ($Clean) { $flags += "--clean-first" }
    Invoke-HeifCMake --build $dir --config Release -j $Jobs @flags
    if ($Platform -in "windows-arm64","windows-x64") {
        $machine = if ($Platform -eq "windows-arm64") { 0xAA64 } else { 0x8664 }
        foreach ($lib in "heif.dll","libde265.dll") {
            $path = Join-Path $dir "stage\lib\$lib"
            $reader = [IO.BinaryReader]::new([IO.File]::OpenRead((Resolve-Path -LiteralPath $path).Path))
            try {
                $reader.BaseStream.Position = 0x3c
                $reader.BaseStream.Position = $reader.ReadUInt32()
                if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne $machine) {
                    throw "$path does not match $Platform"
                }
            } finally { $reader.Dispose() }
        }
    }
    if ($SkipArchive) { return }
    Invoke-HeifCMake "-DPLATFORM=$Platform" "-DSTAGE=$dir\stage" -P "$root\cmake\package.cmake"
}

function Publish-HeifPython {
    param([string]$Stage, [string]$Target, [string]$PlatName, [string]$PythonBin, [bool]$BuildWheel)
    if (-not $PythonBin) { $PythonBin = "python" }
    Invoke-HeifCMake "-DSTAGE=$Stage" "-DTARGET_NAME=$Target" "-DPLAT_NAME=$PlatName" `
        "-DPYTHON_BIN=$PythonBin" "-DBUILD_WHEEL=$BuildWheel" -P "$root\cmake\package_python.cmake"
}
