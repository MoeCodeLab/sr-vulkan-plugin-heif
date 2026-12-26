$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $RootDir

if (-not $Env:PYTHON_BIN) {
    $Env:PYTHON_BIN = (Get-Command python -ErrorAction Stop).Source
}

$Cmake = $Env:CMAKE_EXECUTABLE
if (-not $Cmake) {
    $Found = Get-Command cmake -ErrorAction SilentlyContinue
    if ($Found) {
        $Cmake = $Found.Source
    } else {
        $Candidates = @(
            "C:\Program Files\Microsoft Visual Studio\2022\Professional\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            "C:\Program Files\Microsoft Visual Studio\2022\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            "C:\Program Files\Microsoft Visual Studio\2022\Enterprise\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            "C:\Program Files\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            "C:\Program Files\CMake\bin\cmake.exe"
        )
        foreach ($Cand in $Candidates) {
            if (Test-Path $Cand) {
                $Cmake = $Cand
                break
            }
        }
    }
}
if (-not $Cmake) {
    throw "cmake.exe not found. Please install CMake or Visual Studio CMake tools."
}

$BuildDir = Join-Path $RootDir "build_win"
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

& $Cmake -S $RootDir -B $BuildDir -DCMAKE_BUILD_TYPE=Release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $Cmake --build $BuildDir --config Release -j
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$Env:SR_HEIF_SKIP_CMAKE = "1"
& $Env:PYTHON_BIN setup.py bdist_wheel
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Build completed. Wheels:"
Get-ChildItem (Join-Path $RootDir "dist\*.whl") | Format-Table Name, Length, LastWriteTime
