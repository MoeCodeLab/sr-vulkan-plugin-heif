param(
    [string]$PythonBin = $env:PYTHON_BIN,
    [string]$PlatName = $env:PLAT_NAME,
    [bool]$BuildWheel = ($env:BUILD_WHEEL -notin "OFF","0","false"),
    [string]$BuildDir = $env:BUILD_DIR,
    [int]$Jobs = $(if ($env:JOBS) { $env:JOBS } else { [Environment]::ProcessorCount }),
    [switch]$Clean,
    [ValidateSet("x64","arm64","all")]
    [string]$Arch = "x64"
)
. "$PSScriptRoot\cmake\native.ps1"

foreach ($cpu in Get-HeifWindowsArchitectures $Arch) {
    $tag = if ($cpu -eq "arm64") { "win_arm64" } else { "win_amd64" }
    $target = if ($cpu -eq "arm64") { "ARM64" } else { "x64" }
    $label = if ($cpu -eq "arm64") { "windows-arm64" } else { "windows" }
    if ($BuildWheel -and $PlatName -and ($Arch -eq "all" -or $PlatName -ne $tag)) {
        throw "PLAT_NAME must match -Arch. Leave it unset for automatic selection."
    }
    $dir = if (-not $BuildDir) { Join-Path $root "build\native\windows-$cpu" }
           elseif ($Arch -eq "all") { Join-Path $BuildDir $cpu }
           else { $BuildDir }
    Build-HeifRuntime -Platform "windows-$cpu" -BuildDir $dir -Options @("-A",$target) -Jobs $Jobs -SkipArchive -Clean:$Clean
    Publish-HeifPython -Stage "$dir\stage" -Target $label -PlatName $tag -PythonBin $PythonBin -BuildWheel $BuildWheel
}
