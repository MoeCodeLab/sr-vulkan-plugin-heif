param(
    [int]$Jobs = [Environment]::ProcessorCount,
    [ValidateSet("x64","arm64","all")]
    [string]$Arch = "x64"
)
. "$PSScriptRoot\cmake\native.ps1"

foreach ($cpu in Get-HeifWindowsArchitectures $Arch) {
    $target = if ($cpu -eq "arm64") { "ARM64" } else { "x64" }
    Build-HeifRuntime -Platform "windows-$cpu" -Options @("-A",$target) -Jobs $Jobs
}
