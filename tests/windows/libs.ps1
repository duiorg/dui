# Builds what libs/build.sh builds with MSVC for x64, as COFF archives under the same build\lib\lib*.a names. Sources, the Rust toolchain
# and finished libraries are kept in C:\cache\doui, since C:\doui is replaced on every copy.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location C:\doui\libs
$cache = 'C:\cache\doui'
$out = 'C:\doui\build\lib'
$libs = 'harfbuzz', 'freetype', 'sheenbidi', 'unibreak', 'svgr'
$sources = @(
	@('harfbuzz-15.1.0', 'https://github.com/harfbuzz/harfbuzz/releases/download/15.1.0/harfbuzz-15.1.0.tar.xz', '0fc7c565443a5f4be7da65ac5ee5bd737d9b158dc908708b7689a0a5796b0c8d'),
	@('freetype-2.15.0', 'https://download.savannah.gnu.org/releases/freetype/freetype-2.15.0.tar.xz', '93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5'),
	@('SheenBidi-3.0.0', 'https://github.com/Tehreer/SheenBidi/archive/refs/tags/v3.0.0.tar.gz', '86c56014034739ba39a24c23eb00323b0bf6f737354f665786015fca842af786'),
	@('libunibreak-8.0', 'https://github.com/adah1972/libunibreak/releases/download/libunibreak_8_0/libunibreak-8.0.tar.gz', '9c4fad6e517338a098373acc9f35579ae2c325e6446666fb9ac2666ba15ceba4')
)

$inputs = @('C:\doui\tests\windows\libs.ps1') + (Get-ChildItem config, svgr -Recurse -File | Sort-Object FullName | ForEach-Object FullName)
$stamp = (($inputs | ForEach-Object { (Get-FileHash $_).Hash }) -join '')
$stamp = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($stamp)))).Hash.ToLower()
$shared = "$cache\libs\$stamp"
New-Item -ItemType Directory -Force $out | Out-Null
if ((Get-ChildItem "$shared\lib*.a" -ErrorAction SilentlyContinue).Count -eq $libs.Count) {
	Copy-Item "$shared\lib*.a" $out
	exit 0
}

$vcvars = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -find VC\Auxiliary\Build\vcvars64.bat
cmd /c "`"$vcvars`" >nul && set" | ForEach-Object {
	if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($matches[1])" $matches[2] }
}
$env:RUSTUP_HOME = "$cache\rustup"
$env:CARGO_HOME = "$cache\cargo"
$env:Path = "$cache\cargo\bin;$env:Path"
if (-not (Test-Path "$cache\cargo\bin\rustup.exe")) {
	New-Item -ItemType Directory -Force $cache | Out-Null
	curl.exe -fsSL -o "$cache\rustup-init.exe" https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe
	& "$cache\rustup-init.exe" -y --profile minimal --default-toolchain none --no-modify-path
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
rustup set default-host x86_64-pc-windows-msvc
Push-Location svgr
rustup toolchain install --force-non-host
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$env:CARGO_TARGET_DIR = "$cache\svgr"
$env:RUSTFLAGS = '-Ctarget-feature=+crt-static'
$cargo = Start-Process cargo -ArgumentList 'build', '--quiet', '--release', '--locked' -NoNewWindow -PassThru
$null = $cargo.Handle
Pop-Location

New-Item -ItemType Directory -Force "$cache\src" | Out-Null
foreach ($s in $sources) {
	$name, $url, $sum = $s
	if (Test-Path "$cache\src\$name") { continue }
	$file = "$cache\$($url.Split('/')[-1])"
	if (-not (Test-Path $file) -or (Get-FileHash $file).Hash -ne $sum) {
		"fetching $url"
		curl.exe -fsSL --retry 3 -o $file $url
	}
	if ((Get-FileHash $file).Hash -ne $sum) { throw "${file}: sha256 mismatch" }
	tar -xf $file -C "$cache\src"
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
$src = "$cache\src"

$obj = "$cache\obj"
Remove-Item -Recurse -Force $obj -ErrorAction SilentlyContinue
function Compile($name, $flags, $files) {
	New-Item -ItemType Directory -Force "$obj\$name" | Out-Null
	cl /nologo /c /O2 /MT /DNDEBUG /w /MP /utf-8 "/Fo$obj\$name\" @flags @files
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
	Remove-Item "$out\lib$name.a" -ErrorAction SilentlyContinue
	lib /nologo "/OUT:$out\lib$name.a" "$obj\$name\*.obj"
	if ($LASTEXITCODE) { exit $LASTEXITCODE }
}

$hb = 'HB_NO_MT HB_NO_SETLOCALE HB_NO_GETENV HB_NO_OPEN HB_NO_MMAP HB_NO_ATEXIT HB_DISABLE_DEPRECATED
	HB_NO_BUFFER_MESSAGE HB_NO_BUFFER_SERIALIZE HB_NO_BUFFER_VERIFY HB_NO_DRAW HB_NO_PAINT
	HB_NO_FACE_COLLECT_UNICODES HB_NO_LAYOUT_COLLECT_GLYPHS HB_NO_LAYOUT_UNUSED HB_NO_MATH HB_NO_META HB_NO_NAME
	HB_NO_OT_FONT_GLYPH_NAMES HB_NO_STYLE HB_NO_VERTICAL HB_NO_SUBSET_DEPEND' -split '\s+' | ForEach-Object { "/D$_" }
Compile harfbuzz (@('/std:c++17', '/GR-', '/D_HAS_EXCEPTIONS=0') + $hb) @("/Tp$src\harfbuzz-15.1.0\src\harfbuzz.cc")

$ft = "$src\freetype-2.15.0"
$ftFiles = 'base/ftsystem base/ftinit base/ftdebug base/ftbase base/ftbitmap base/ftmm truetype/truetype cff/cff psaux/psaux psnames/psnames sfnt/sfnt smooth/smooth' -split ' ' | ForEach-Object { "$ft\src\$_.c" }
Compile freetype @('/DFT2_BUILD_LIBRARY', '/DFT_CONFIG_OPTIONS_H=<ft_options.h>', '/DFT_CONFIG_MODULES_H=<ft_modules.h>', "/I$PWD\config", "/I$ft\include") $ftFiles

$sb = "$src\SheenBidi-3.0.0"
Compile sheenbidi @('/DSB_CONFIG_UNITY', "/I$sb\Headers", "/I$sb\Source") @("$sb\Source\SheenBidi.c")

$ubFiles = 'unibreakbase unibreakdef linebreak linebreakdata linebreakdef eastasianwidthdef emojidef graphemebreak wordbreak' -split ' ' | ForEach-Object { "$src\libunibreak-8.0\src\$_.c" }
Compile unibreak @() $ubFiles

$cargo.WaitForExit()
if ($cargo.ExitCode) { exit $cargo.ExitCode }
Copy-Item "$cache\svgr\release\svgr.lib" "$out\libsvgr.a"

New-Item -ItemType Directory -Force $shared | Out-Null
Copy-Item "$out\lib*.a" $shared
Get-ChildItem "$out\lib*.a" | Format-Table Name, Length -HideTableHeaders
