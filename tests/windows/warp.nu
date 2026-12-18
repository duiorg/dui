# The tests' Direct3D 12 without a GPU: WARP 1.0.23 from NuGet, as Windows' own WARP fails on
# dui's fragment shader. It only loads in x64 processes on an x64 machine, so not under Arm's
# emulation. Test builds load the DLL DUI_WARP names (dui/platform_windows.odin); it must not sit
# beside an exe, where Direct3D would load it by itself.
const VERSION = "1.0.23"
const PACKAGE = "https://api.nuget.org/v3-flatcontainer/microsoft.direct3d.warp/1.0.23/microsoft.direct3d.warp.1.0.23.nupkg"
const PACKAGE_SHA256 = "700769c2beeea43561f0a0e4337532fbd712be37db8a005ab72f17823f34f3f5"
const DLL_SHA256 = "8b8b327d7c8afad4b0af38a0720b218194947e861d3bf2853bfb79c45d40377d"

export def --env use-warp [tools: string = 'C:\tools'] {
	let arch = $env.PROCESSOR_ARCHITECTURE
	let alt_arch = $env.PROCESSOR_ARCHITEW6432? | default ""
	if $arch == "ARM64" or $alt_arch == "ARM64" {
		print -e "--d3d12 needs an x64 machine: WARP 1.0.23 refuses to load on Arm, even under x64 emulation (Windows error 1114)"
		exit 1
	}
	load-env {DUI_WARP: (warp-dll $tools), SDL_GPU_DRIVER: direct3d12}
}

# The DLL's path, fetched first if missing.
export def warp-dll [tools: string = 'C:\tools']: nothing -> string {
	let dll = $tools | path join warp $VERSION d3d10warp.dll
	if not ($dll | path exists) or (open --raw $dll | hash sha256) != $DLL_SHA256 {
		fetch ($dll | path dirname)
	}

	$dll
}

def fetch [dir: string] {
	let tmp = $env.TEMP | path join $"dui-warp-($nu.pid)"
	mkdir $tmp
	try {
		let nupkg = $tmp | path join warp.zip
		print $"fetching ($PACKAGE)"
		^curl -fsSL --retry 3 -o $nupkg $PACKAGE
		let got = open --raw $nupkg | hash sha256
		if $got != $PACKAGE_SHA256 { error make {msg: $"($PACKAGE): sha256 ($got), want ($PACKAGE_SHA256)"} }

		^tar -xf $nupkg -C $tmp build/native/bin/x64/d3d10warp.dll
		let dll = $tmp | path join build native bin x64 d3d10warp.dll
		let got = open --raw $dll | hash sha256
		if $got != $DLL_SHA256 { error make {msg: $"d3d10warp.dll: sha256 ($got), want ($DLL_SHA256)"} }

		mkdir $dir
		mv -f $dll ($dir | path join d3d10warp.dll)
	} finally {
		rm -rf $tmp
	}
}
