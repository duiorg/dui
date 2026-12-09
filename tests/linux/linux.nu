#!/usr/bin/env nu
# Runs a command in the Linux image with the repo mounted at /dui, under a virtual X display with a
# window manager (display.nu). Needs Docker (OrbStack). The image is rebuilt when the Dockerfile or
# the tool versions (mise.toml, the Rust toolchain) change.
#   tests/linux/linux.nu nu tests/linux/test.nu   every test (mise run test:linux)
#   tests/linux/linux.nu odin test tests -out:build/linux/tests
#   tests/linux/linux.nu --build   rebuild the image first
#   tests/linux/linux.nu --amd64 nu tests/linux/test.nu   on x86_64 (emulated on Apple silicon)
#   tests/linux/linux.nu --wayland nu tests/linux/test.nu   under a Wayland compositor (sway) instead
# --amd64 keeps its builds apart, in build/linux-amd64 and deps/.cache/linux-amd64, so both
# architectures can run at once; each writes its own dui/libdui_linux_<arch>.a.

def --wrapped main [...args: string] {
	let flags = $args | take while { $in in [--build --amd64 --wayland] }
	let cmd = $args | skip ($flags | length)
	let amd64 = "--amd64" in $flags
	let root = $env.FILE_PWD | path join ../.. | path expand
	let tools = open ($root | path join mise.toml) | get tools
	let versions = {
		ODIN_VERSION: $tools.odin
		NAGA_VERSION: ($tools | get 'cargo:naga-cli')
		RUST_VERSION: (open ($root | path join deps/resvg_ffi/rust-toolchain.toml) | get toolchain.channel)
	}
	let key = $"($versions | to json -r)(open --raw ($env.FILE_PWD | path join Dockerfile))" | hash md5 | str substring 0..11
	let image = if $amd64 { $"dui-linux-amd64:($key)" } else { $"dui-linux:($key)" }
	# Always named: an --amd64 build leaves the base image's tag on amd64.
	let native = if $nu.os-info.arch == aarch64 { "linux/arm64" } else { "linux/amd64" }
	let platform = [--platform (if $amd64 { "linux/amd64" } else { $native })]
	if "--build" in $flags or (^docker images -q $image | str trim) == "" {
		let args = $versions | items {|k, v| [--build-arg $"($k)=($v)"] } | flatten
		^docker build ...$platform -t $image ...$args $env.FILE_PWD
	}
	if ($cmd | is-empty) { return }
	let tty = if (is-terminal --stdin) { [-it] } else { [] }
	let apart = if $amd64 {
		let dir = $root | path join build/linux-amd64
		mkdir $dir ($root | path join deps/.cache/linux-amd64)
		[
			-v $"($dir):/dui/build/linux"
			-v $"($root)/deps/.cache/linux-amd64:/dui/deps/.cache/linux"
			-v dui-linux-amd64-cargo:/usr/local/cargo/registry
		]
	} else {
		[-v dui-linux-cargo:/usr/local/cargo/registry]
	}
	let wayland = if "--wayland" in $flags { [-e DUI_WAYLAND=1] } else { [] }
	(^docker run --rm ...$tty ...$platform
		-v $"($root):/dui"
		...$apart
		...$wayland
		-e LIBS_CACHE=/dui/build/linux/libs
		-e $"DUI_CMD=($cmd | to json --raw)"
		$image nu tests/linux/display.nu)
}
