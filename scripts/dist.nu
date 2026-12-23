#!/usr/bin/env nu
# Copies dui and video into build/dist, which the tests and examples build against, then zips dui
# with the platform libraries dui/ holds (deps/build.nu writes them) as build/dui-<version>.zip.
# A zip that lacks a platform names the ones it has: build/dui-<version>-macos-arm64.zip. The
# version is --version, or the tag at HEAD; without either the name has none.
#   scripts/dist.nu                  what mise run dist runs
#   scripts/dist.nu --version v1.2.0 --all   fail unless every platform is there, as scripts/release.nu does

# What an app needs in dui/ to build on each platform. Windows takes the SPIR-V shaders too, for
# Vulkan.
const PLATFORMS = [
	[name files];
	[macos-arm64 [libdui_darwin_arm64.a gpu.metal]]
	[linux-amd64 [libdui_linux_amd64.a gpu.vert.spv gpu.frag.spv]]
	[linux-arm64 [libdui_linux_arm64.a gpu.vert.spv gpu.frag.spv]]
	[windows-amd64 [libdui_windows_amd64.lib gpu.vert.dxil gpu.frag.dxil gpu.vert.spv gpu.frag.spv]]
]

def main [--version: string, --all, --no-zip] {
	cd ($env.FILE_PWD | path join ..)
	let shader_time = ls dui/gpu.wgsl | get 0.modified
	let checked = $PLATFORMS | each {|platform|
		let missing = $platform.files | where { not ($"dui/($in)" | path exists) }
		let stale = $platform.files | where {
			(
				($in | str ends-with .spv)
				and ($in not-in $missing)
				and ((ls $"dui/($in)").0.modified < $shader_time)
			)
		}
		let why = if ($missing | is-not-empty) {
			let names = $missing | each { $'dui/($in)' } | str join ', '
			$"no ($names)"
		} else if ($stale | is-not-empty) {
			"SPIR-V shaders older than gpu.wgsl (scripts/spirv.nu)"
		}
		{name: $platform.name, why: $why}
	}
	let have = $checked | where why == null | get name
	let lacking = $checked | where why != null
	if $all and ($lacking | is-not-empty) {
		$lacking | each { print -e $"($in.name): ($in.why)" }
		error make {msg: "the zip lacks platforms"}
	}

	let libs = $PLATFORMS | each { $in.files.0 }
	let includes = $libs
		| each { [--include $"/($in)"] }
		| flatten
	let filters = [...$includes --exclude "/libdui*.a*" --exclude "/libdui*.lib*" --exclude gpu.wgsl --exclude .DS_Store --exclude "*.dll"]
	mkdir build/dist/dui build/dist/video
	let changed = ^rsync -a -i --delete --delete-excluded ...$filters dui/ LICENSE build/dist/dui/ | str trim
	^rsync -a --delete video/ build/dist/video/

	if $no_zip { return }

	if ($have | is-empty) {
		print "build/dist filled; no zip, as dui/ has no platform's library"
		return
	}

	let tag = ^git describe --tags --exact-match HEAD | complete
	let found = if $tag.exit_code == 0 {
		$tag.stdout | str trim
	}
	let chosen = $version | default $found
	let version_part = if $chosen != "" {
		[$chosen]
	} else {
		[]
	}
	let platforms_part = if ($lacking | is-empty) {
		[]
	} else {
		$have
	}
	let parts = [dui ...$version_part ...$platforms_part]
	let zip = $"build/($parts | str join '-').zip"
	if $changed != "" or not ($zip | path exists) {
		glob build/dui*.zip
			| each { rm -f $in }
			| ignore
		do {
			cd build/dist
			^zip -qrX $"../($zip | path basename)" dui
		}
	}
	print $"($zip): ($have | str join ', ')"
	$lacking
		| each { print $"  without ($in.name): ($in.why)" }
		| ignore
}
