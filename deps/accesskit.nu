#!/usr/bin/env nu
# Puts AccessKit's static library in deps/.cache/<os>/accesskit: the prebuilt one on macOS, built
# from source elsewhere (the release has no arm64 Linux lib, and its Windows one links the DLL C
# runtime where Odin links the static one).

def main [] {
	cd $env.FILE_PWD
	let version = "0.23.2"
	let os = $nu.os-info.name
	let dir = if $os == macos {
		".cache/accesskit"
	} else {
		$".cache/($os)/accesskit"
	}

	let version_file = $"($dir)/.version"
	let current = if ($version_file | path exists) {
		open --raw $version_file | decode utf-8 | str trim
	}
	if $current == $version { return }

	let tmp = mktemp -d
	try {
		if $os == macos {
			let zip = $"($tmp)/accesskit.zip"
			^curl -fsSL -o $zip $"https://github.com/AccessKit/accesskit-c/releases/download/($version)/accesskit-c-($version).zip"
			check $zip "c7fa84f8f34fca909f662375737a54f98b17cf9eae51fffd94ab3d9f662e3681"
			let lib = $"accesskit-c-($version)/lib/macos/arm64/static/libaccesskit.a"
			^unzip -q $zip $lib -d $tmp
			mkdir $dir
			mv -f $"($tmp)/($lib)" $"($dir)/libaccesskit.a"
		} else {
			let tgz = $"($tmp)/accesskit.tar.gz"
			^curl -fsSL -o $tgz $"https://github.com/AccessKit/accesskit-c/archive/refs/tags/($version).tar.gz"
			check $tgz "dca8250dad6b2d21b6bf9bf6bc9e7fa6ede0ff21c0858e952b912d9ddf50ffc8"
			^tar -xzf $tgz -C $tmp
			let target = $env.PWD | path join $".cache/($os)/accesskit-target"
			# The toolchain resvg_ffi builds with, so the two copies of Rust's std agree.
			let rust = open resvg_ffi/rust-toolchain.toml | get toolchain.channel
			let rustflags = if $os == windows {
				{RUSTFLAGS: "-Ctarget-feature=+crt-static"}
			} else {
				{}
			}
			do {
				cd $"($tmp)/accesskit-c-($version)"
				with-env ({CARGO_TARGET_DIR: $target} | merge $rustflags) { ^cargo $"+($rust)" build --quiet --release --locked --lib }
			}
			let lib = if $os == windows {
				"accesskit.lib"
			} else {
				"libaccesskit.a"
			}
			mkdir $dir
			cp $"($target)/release/($lib)" $"($dir)/($lib)"
		}
		$version | save -f $"($dir)/.version"
	} finally {
		rm -rf $tmp
	}
}

def check [file: string, want: string] {
	let got = open --raw $file | hash sha256
	if $got != $want {
		error make {msg: $"($file): sha256 ($got), want ($want)"}
	}
}
