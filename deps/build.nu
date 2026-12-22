#!/usr/bin/env nu
# Builds the libraries dui links and merges them into dui/libdui_<os>_<arch>.a (.lib on Windows),
# which dui/libdui_*.odin pick: HarfBuzz (shaping), FreeType (fonts, outlines, rasteriser),
# SheenBidi (bidi, script runs), libunibreak (line and grapheme breaks), resvg (resvg_ffi/, SVG),
# SDL3 (windows, input, GPU; needs cmake) and AccessKit (accesskit.nu). Sources are pinned tarballs, downloaded once into deps/.cache and checked against
# their SHA-256; resvg needs the Rust toolchain resvg_ffi/rust-toolchain.toml pins. Finished libraries
# are kept by input hash in /tmp/dui/libs (LIBS_CACHE to change it); `deps/build.nu stamp` prints
# the hash. On Linux it builds in build/linux and deps/.cache/linux, so a Mac and a Linux container
# can share one checkout. On Windows it builds x64 with MSVC (cl, lib, Ninja, Rust's msvc target)
# against the static C runtime, which Odin links.

const sources = [
	[name url sum];
	[harfbuzz-15.1.0 https://github.com/harfbuzz/harfbuzz/releases/download/15.1.0/harfbuzz-15.1.0.tar.xz 0fc7c565443a5f4be7da65ac5ee5bd737d9b158dc908708b7689a0a5796b0c8d]
	[freetype-2.15.0 https://download.savannah.gnu.org/releases/freetype/freetype-2.15.0.tar.xz 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5]
	[SheenBidi-3.0.0 https://github.com/Tehreer/SheenBidi/archive/refs/tags/v3.0.0.tar.gz 86c56014034739ba39a24c23eb00323b0bf6f737354f665786015fca842af786]
	[libunibreak-8.0 https://github.com/adah1972/libunibreak/releases/download/libunibreak_8_0/libunibreak-8.0.tar.gz 9c4fad6e517338a098373acc9f35579ae2c325e6446666fb9ac2666ba15ceba4]
	[SDL3-3.4.18 https://github.com/libsdl-org/SDL/releases/download/release-3.4.18/SDL3-3.4.18.tar.gz 9c75cf16330322c217dedd2e0609f1124f1b54b8633e763467b4684d0f4334a3]
]
const libs = [harfbuzz freetype sheenbidi unibreak resvg_ffi SDL3]

const os = $nu.os-info.name
const mac = $os == macos
const win = $os == windows
const cache = if $mac {
	".cache"
} else {
	$".cache/($os)"
}
# Named as Odin names the target. Odin only targets x64 on Windows, so MSVC builds that there.
const arch = if $win or $nu.os-info.arch == x86_64 {
	"amd64"
} else {
	"arm64"
}
const target = if $win {
	$"../dui/libdui_windows_($arch).lib"
} else if $mac {
	$"../dui/libdui_darwin_($arch).a"
} else {
	$"../dui/libdui_linux_($arch).a"
}

def lib-file [dir: string, name: string] {
	if $win {
		$"($dir)/($name).lib"
	} else {
		$"($dir)/lib($name).a"
	}
}

def place [out: string] {
	let archives = $libs
		| each {|lib| lib-file $out $lib }
		| append (lib-file $"($cache)/accesskit" accesskit)
	let tmp = $"($target).($nu.pid)"
	if $mac {
		^libtool -static -no_warning_for_no_symbols -o $tmp ...$archives e> /dev/null
	} else if $win {
		quiet lib /NOLOGO $"/OUT:($tmp)" ...$archives
	} else {
		let commands = [
			$"create ($tmp)"
			...($archives | each {|archive| $"addlib ($archive)" })
			save
			end
		]
		$commands | str join "\n" | ^ar -M
	}
	mv -f $tmp $target
}

def publish [out: string, shared: string] {
	mkdir $shared
	for lib in $libs {
		let file = lib-file $out $lib | path basename
		cp $"($out)/($file)" $"($shared)/($file).($nu.pid)"
		mv -f $"($shared)/($file).($nu.pid)" $"($shared)/($file)"
	}
}

# A copy of SDL with patches/ applied, for Linux and Windows: they only touch its X11 and Vulkan
# backends. git applies them as Windows has no patch; the ceiling keeps it from taking the paths as
# this repo's.
def patched-sdl [src: string]: nothing -> string {
	let dir = $env.PWD | path join $"($cache)/sdl3-src"
	rm -rf $dir
	cp -r $src $dir
	with-env {GIT_CEILING_DIRECTORIES: ($dir | path dirname)} {
		for patch in (glob patches/sdl-*.patch | sort) { ^git -C $dir apply $patch }
	}
	$dir
}

def archive [out: string, name: string, objs: list<string>] {
	let lib = lib-file $out $name
	rm -f $lib
	if $win {
		quiet lib /NOLOGO $"/OUT:($lib)" ...$objs
	} else {
		^ar rcs $lib ...$objs
	}
}

# Runs a command and shows its output only if it fails: cl names every file it compiles.
def --wrapped quiet [cmd: string, ...args: string] {
	let res = run-external $cmd ...$args | complete
	if $res.exit_code != 0 {
		print -e $res.stdout $res.stderr
		error make {msg: $"($cmd) exited with ($res.exit_code)"}
	}
}

# Takes the compiler, linker and SDK paths from Visual Studio's vcvars64.bat, unless the shell
# already has them.
def --env msvc-env [] {
	if (which cl | is-not-empty) { return }

	let vswhere = $env."ProgramFiles(x86)" | path join "Microsoft Visual Studio/Installer/vswhere.exe"
	let found = ^$vswhere -latest -products "*" -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find VC/Auxiliary/Build/vcvars64.bat | lines
	if ($found | is-empty) { error make {msg: "no Visual Studio with the C++ x64 tools (install Build Tools, Desktop development with C++)"} }
	let bat = $nu.temp-dir | path join $"dui-vcvars-($nu.pid).bat"
	$"@call \"($found.0)\" >nul\r\n@set\r\n" | save -f $bat
	let vars = ^cmd /d /c $bat
		| lines
		| parse "{name}={value}"
		| where name not-in [PWD FILE_PWD CURRENT_FILE]
	rm $bat
	load-env ($vars | transpose -r -d)
}

# The hash of what the libraries are built from, which names their cache.
def stamp [] {
	let inputs = ["build.nu" ...(glob config/* | sort) ...(glob patches/* | sort) ...(glob resvg_ffi/** --no-dir --exclude [target/**] | sort)]
	let cc_version = if $win {
		^cl | complete | get stderr | lines | first
	} else {
		^cc --version | lines | first
	}
	let contents = $inputs | each {|input| open --raw $input | into binary }
	let version = $"($cc_version)\n" | into binary
	[...$contents $version] | bytes collect | hash sha256
}

def "main stamp" [] {
	cd $env.FILE_PWD
	if $win { msvc-env }

	stamp
}

def main [] {
	cd $env.FILE_PWD
	let lib_dir = if $mac {
		"../build/lib"
	} else {
		$"../build/($os)/lib"
	}
	let out = $env.PWD | path join $lib_dir | path expand
	if $win { msvc-env }

	^$nu.current-exe accesskit.nu

	if (which cargo | is-empty) { error make {msg: "cargo not found (install rustup: https://rustup.rs)"} }
	if (which cmake | is-empty) { error make {msg: "cmake not found (brew install cmake)"} }
	if $win and (which ninja | is-empty) { error make {msg: "ninja not found (tests/windows/setup.nu)"} }

	let stamp = stamp
	let default_cache = if $win {
		$nu.temp-dir | path join dui/libs
	} else {
		"/tmp/dui/libs"
	}
	let cache_dir = $env.LIBS_CACHE? | default $default_cache
	let shared = $cache_dir | path join $stamp

	let complete = $libs | all {|lib| lib-file $out $lib | path exists }
	let cached = $libs | all {|lib| lib-file $shared $lib | path exists }
	let built = ($"($out)/stamp" | path exists) and (open --raw $"($out)/stamp" | decode utf-8 | str trim) == $stamp
	if $complete and $built {
		if not $cached { publish $out $shared }
		place $out
		return
	}
	if $cached {
		mkdir $out
		for lib in $libs { cp (lib-file $shared $lib) $"($out)/" }
		$stamp | save -f $"($out)/stamp"
		place $out
		return
	}

	mkdir .cache/src
	for source in $sources {
		if ($".cache/src/($source.name)" | path exists) { continue }

		let file = $".cache/($source.url | path basename)"
		if not ($file | path exists) or (open --raw $file | hash sha256) != $source.sum {
			print $"fetching ($source.url)"
			^curl -fsSL --retry 3 --retry-all-errors -o $"($file).part" $source.url
			mv -f $"($file).part" $file
		}
		let got = open --raw $file | hash sha256
		if $got != $source.sum { error make {msg: $"($file): sha256 ($got), want ($source.sum)"} }
		^tar -xf $file -C .cache/src
	}
	let src = $env.PWD | path join .cache/src
	let config = $env.PWD | path join config

	let obj = $env.PWD | path join $"($cache)/obj"
	rm -rf $obj
	mkdir $obj $out
	let cflags = if $mac {
		[-c -O2 -DNDEBUG -w -Wno-everything -mmacosx-version-min=13.0]
	} else if $win {
		[/nologo /c /O2 /MT /DNDEBUG /w /utf-8]
	} else {
		[-c -O2 -DNDEBUG -w -fPIC]
	}
	let cxx = if $win {
		[/TP /std:c++17 /GR- /EHs-c- /D_HAS_EXCEPTIONS=0 /bigobj]
	} else {
		[-x c++ -std=c++17 -fno-exceptions -fno-rtti]
	}

	# HarfBuzz as its amalgamation, single threaded; FreeType draws the outlines, so no hb draw/paint.
	let hb_flags = [-DHB_NO_MT -DHB_NO_SETLOCALE -DHB_NO_GETENV -DHB_NO_OPEN -DHB_NO_MMAP -DHB_NO_ATEXIT
		-DHB_DISABLE_DEPRECATED -DHB_NO_BUFFER_MESSAGE -DHB_NO_BUFFER_SERIALIZE -DHB_NO_BUFFER_VERIFY
		-DHB_NO_DRAW -DHB_NO_PAINT -DHB_NO_FACE_COLLECT_UNICODES -DHB_NO_LAYOUT_COLLECT_GLYPHS
		-DHB_NO_LAYOUT_UNUSED -DHB_NO_MATH -DHB_NO_META -DHB_NO_NAME -DHB_NO_OT_FONT_GLYPH_NAMES -DHB_NO_STYLE
		-DHB_NO_VERTICAL -DHB_NO_SUBSET_DEPEND]
	let hb_args = [...$cxx ...$hb_flags $"($src)/harfbuzz-15.1.0/src/harfbuzz.cc"]
	mut units = [[name args]; [hb_harfbuzz $hb_args]]

	# FreeType: TrueType, CFF/CFF2 and variations, unhinted (config/ft_options.h), memory streams only.
	let ft = $"($src)/freetype-2.15.0"
	let ft_modules = [base/ftsystem base/ftinit base/ftdebug base/ftbase base/ftbitmap base/ftmm truetype/truetype cff/cff psaux/psaux psnames/psnames sfnt/sfnt smooth/smooth]
	for module in $ft_modules {
		let args = [
			-DFT2_BUILD_LIBRARY
			'-DFT_CONFIG_OPTIONS_H=<ft_options.h>'
			'-DFT_CONFIG_MODULES_H=<ft_modules.h>'
			$"-I($config)"
			$"-I($ft)/include"
			$"($ft)/src/($module).c"
		]
		$units = $units | append {name: $"ft_($module | path basename)", args: $args}
	}

	let sb = $"($src)/SheenBidi-3.0.0"
	$units = $units | append {name: sb_sheenbidi, args: [-DSB_CONFIG_UNITY $"-I($sb)/Headers" $"-I($sb)/Source" $"($sb)/Source/SheenBidi.c"]}

	let ub_modules = [unibreakbase unibreakdef linebreak linebreakdata linebreakdef eastasianwidthdef emojidef graphemebreak wordbreak]
	for module in $ub_modules {
		$units = $units | append {name: $"ub_($module)", args: [$"($src)/libunibreak-8.0/src/($module).c"]}
	}

	let resvg_ffi_target = $env.PWD | path join $"($cache)/resvg_ffi"
	let sdl_build = $env.PWD | path join $"($cache)/sdl3"
	rm -rf $sdl_build
	let sdl_flags = if $win {
		[-G Ninja -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded]
	} else {
		[-DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 -DCMAKE_POSITION_INDEPENDENT_CODE=ON]
	}
	let ext = if $win {
		"obj"
	} else {
		"o"
	}
	let compiler = if $win {
		"cl"
	} else {
		"cc"
	}
	let sdl_src = if $mac {
		$"($src)/SDL3-3.4.18"
	} else {
		patched-sdl $"($src)/SDL3-3.4.18"
	}
	let jobs = [
		{||
			cd resvg_ffi
			# Odin links the static C runtime on Windows, so Rust's std must too.
			let rustflags = if $win {
				{RUSTFLAGS: "-Ctarget-feature=+crt-static"}
			} else {
				{}
			}
			with-env ({MACOSX_DEPLOYMENT_TARGET: "13.0", CARGO_TARGET_DIR: $resvg_ffi_target} | merge $rustflags) {
				^cargo build --quiet --release --locked
			}
		}
		{||
			(quiet cmake -S $sdl_src -B $sdl_build -DCMAKE_BUILD_TYPE=Release ...$sdl_flags
				-DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF)
			quiet cmake --build $sdl_build -j
		}
	] ++ ($units | each {|unit|
		let o = $"($obj)/($unit.name).($ext)"
		let output = if $win {
			[$"/Fo($o)"]
		} else {
			[-o $o]
		}
		{|| quiet $compiler ...$cflags ...$unit.args ...$output }
	})
	$jobs
		| par-each --threads ($jobs | length) {|job| do $job }
		| ignore

	let names = $units | get name
	let objs = {|prefix|
		$names
			| where ($it | str starts-with $prefix)
			| each {|name| $"($obj)/($name).($ext)" }
			| sort
	}
	archive $out harfbuzz (do $objs hb_)
	archive $out freetype (do $objs ft_)
	archive $out sheenbidi (do $objs sb_)
	archive $out unibreak (do $objs ub_)
	let sdl_lib = if $win {
		$"($sdl_build)/SDL3-static.lib"
	} else {
		$"($sdl_build)/libSDL3.a"
	}
	cp $sdl_lib (lib-file $out SDL3)
	# resvg's copy of Rust's std would clash with AccessKit's, so only its entry points stay global.
	if $mac {
		let objs = $"($resvg_ffi_target)/objs"
		rm -rf $objs
		mkdir $objs
		do {
			cd $objs
			^ar x $"($resvg_ffi_target)/release/libresvg_ffi.a"
		}
		# -S: without it the debug map points dsymutil at objs/, which warns once the cache moves.
		(^ld -r -S -platform_version macos 13.0 13.0 -o $"($resvg_ffi_target)/resvg_ffi.o" -exported_symbol _resvg_ffi_parse
			-exported_symbol _resvg_ffi_render -exported_symbol _resvg_ffi_free ...(glob $"($objs)/*.o" | sort))
		archive $out resvg_ffi [$"($resvg_ffi_target)/resvg_ffi.o"]
	} else if $win {
		# COFF has no local symbols to turn them into, so the rest of resvg's crate object gets names
		# of its own; the std objects both libraries share are the same files, so either copy does.
		let llvm = do {
			cd resvg_ffi
			^rustc --print target-libdir
		}
			| str trim
			| path dirname
			| path join bin
		if not ($llvm | path join llvm-objcopy.exe | path exists) {
			error make {msg: "llvm-objcopy not found (rustup component add llvm-tools; tests/windows/setup.nu does)"}
		}
		let ar = $llvm | path join llvm-ar.exe
		let lib = lib-file $out resvg_ffi
		cp $"($resvg_ffi_target)/release/resvg_ffi.lib" $lib
		let objs = $"($resvg_ffi_target)/objs"
		rm -rf $objs
		mkdir $objs
		let entries = [resvg_ffi_parse resvg_ffi_render resvg_ffi_free]
		let members = ^$ar t $lib | lines | where ($it | str starts-with "resvg_ffi-")
		for member in $members {
			do {
				cd $objs
				^$ar x $lib $member
			}
			let o = $objs | path join $member
			let defined = ^($llvm | path join llvm-nm.exe) --defined-only --extern-only --format=just-symbols $o
				| lines
			let map = $"($o).syms"
			let renames = $defined
				| where $it not-in $entries
				| each { $"($in) dui_resvg.($in)\n" }
				| str join
			$renames | save -f $map
			quiet ($llvm | path join llvm-objcopy.exe) $"--redefine-syms=($map)" $o
			do {
				cd $objs
				quiet $ar r --format=coff $lib $member
			}
		}
	} else {
		let o = $"($resvg_ffi_target)/resvg_ffi.o"
		^ld -r -o $o --whole-archive $"($resvg_ffi_target)/release/libresvg_ffi.a"
		# The rename gives its COMDAT group its own name: under AccessKit's, the linker drops one copy
		# and AccessKit's references to the other, now local, fail to link on x86_64.
		(^objcopy -w --keep-global-symbol=resvg_ffi_parse --keep-global-symbol=resvg_ffi_render
			--keep-global-symbol=resvg_ffi_free --redefine-sym DW.ref.rust_eh_personality=DW.ref.resvg_ffi_eh_personality $o)
		archive $out resvg_ffi [$o]
	}

	$stamp | save -f $"($out)/stamp"
	publish $out $shared
	place $out
	$libs
		| each {|lib| ls (lib-file $out $lib) }
		| flatten
		| select name size
		| print
}
