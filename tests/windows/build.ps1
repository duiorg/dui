param([switch]$SkipTests)
Set-Location C:\doui
$env:Path += ';C:\tools\odin'
New-Item -ItemType Directory -Force build | Out-Null
powershell -NoProfile -ExecutionPolicy Bypass -File C:\doui\tests\windows\libs.ps1
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if (-not $SkipTests) {
	odin test tests -vet -out:build/tests.exe
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
odin build examples/gallery -vet -o:speed -out:build/gallery.exe
if ($LASTEXITCODE) { exit $LASTEXITCODE }
Copy-Item C:\tools\odin\vendor\sdl3\SDL3.dll, C:\tools\odin\vendor\sdl3\ttf\SDL3_ttf.dll build
