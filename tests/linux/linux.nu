#!/usr/bin/env nu
# Runs a command in the Linux image with the repo mounted at /dui, under a virtual X display with a
# window manager (display.nu). Needs Docker (OrbStack). The image is rebuilt when the Dockerfile or
# the tool versions (mise.toml, the Rust toolchain) change.
#   tests/linux/linux.nu nu tests/linux/test.nu   every test (mise run test:linux)
#   tests/linux/linux.nu odin test tests -out:build/linux/tests
#   tests/linux/linux.nu --build   rebuild the image first

def --wrapped main [...args: string] {
	let build = ($args | get -o 0) == "--build"
	let cmd = if $build { $args | skip 1 } else { $args }
	let root = $env.FILE_PWD | path join ../.. | path expand
	let tools = open ($root | path join mise.toml) | get tools
	let versions = {
		ODIN_VERSION: $tools.odin
		NAGA_VERSION: ($tools | get 'cargo:naga-cli')
		RUST_VERSION: (open ($root | path join deps/resvg_ffi/rust-toolchain.toml) | get toolchain.channel)
	}
	let key = $"($versions | to json -r)(open --raw ($env.FILE_PWD | path join Dockerfile))" | hash md5 | str substring 0..11
	let image = $"dui-linux:($key)"
	if $build or (^docker images -q $image | str trim) == "" {
		let args = $versions | items {|k, v| [--build-arg $"($k)=($v)"] } | flatten
		^docker build -t $image ...$args $env.FILE_PWD
	}
	if ($cmd | is-empty) { return }
	let tty = if (is-terminal --stdin) { [-it] } else { [] }
	(^docker run --rm ...$tty
		-v $"($root):/dui"
		-v dui-linux-cargo:/usr/local/cargo/registry
		-e LIBS_CACHE=/dui/build/linux/libs
		-e $"DUI_CMD=($cmd | to json --raw)"
		$image nu tests/linux/display.nu)
}
