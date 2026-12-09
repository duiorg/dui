# Installs Nushell into C:\tools\nu, then the rest of the toolchain with setup.nu. The only step
# that needs PowerShell; run it once on a fresh machine (Visual Studio Build Tools with the C++
# workload must be there):
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\windows\bootstrap.ps1
param([string]$Tools = 'C:\tools')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$version = '0.117.0'
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'aarch64' } else { 'x86_64' }
$sums = @{
	aarch64 = '68f4188b0ddb883ec17d9265909e18c4cc551bbd6b61c82fa6c5c641afc3198f'
	x86_64  = '8a135f25d3f22f1542107eb117e94628af35ce65402cbc098bfb26914227d3b2'
}
$dir = "$Tools\nu"
$have = if (Test-Path "$dir\nu.exe") { & "$dir\nu.exe" --version } else { '' }
if ($have -ne $version) {
	$zip = "$env:TEMP\nu-$version.zip"
	curl.exe -fsSL --retry 3 -o $zip "https://github.com/nushell/nushell/releases/download/$version/nu-$version-$arch-pc-windows-msvc.zip"
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
	if ((Get-FileHash $zip).Hash -ne $sums[$arch]) { throw "${zip}: sha256 mismatch" }
	Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
	Expand-Archive $zip $dir
	Remove-Item $zip
}
$path = [Environment]::GetEnvironmentVariable('Path', 'User')
if (($path -split ';') -notcontains $dir) {
	[Environment]::SetEnvironmentVariable('Path', "$dir;$path", 'User')
}
& "$dir\nu.exe" "$PSScriptRoot\setup.nu" --tools $Tools
exit $LASTEXITCODE
