#!/usr/bin/env nu
# Builds the libraries dui links and merges them into dui/libdui.a: HarfBuzz (shaping), FreeType
# (fonts, outlines, rasteriser), SheenBidi (bidi, script runs), libunibreak (line and grapheme
# breaks), resvg (resvg_ffi/, SVG), SDL3 (windows, input, GPU; needs cmake) and AccessKit (prebuilt,
# accesskit.nu). Sources are pinned tarballs, downloaded once into deps/.cache and checked against
# their SHA-256; resvg needs the Rust toolchain resvg_ffi/rust-toolchain.toml pins. Finished libraries
# are kept by input hash in /tmp/dui/libs (LIBS_CACHE to change it). On Linux it writes
# dui/libdui_linux.a and builds in build/linux and deps/.cache/linux, so a Mac and a Linux container
# can share one checkout.

const sources = [
	[name url sum];
	[harfbuzz-15.1.0 https://github.com/harfbuzz/harfbuzz/releases/download/15.1.0/harfbuzz-15.1.0.tar.xz 0fc7c565443a5f4be7da65ac5ee5bd737d9b158dc908708b7689a0a5796b0c8d]
	[freetype-2.15.0 https://download.savannah.gnu.org/releases/freetype/freetype-2.15.0.tar.xz 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5]
	[SheenBidi-3.0.0 https://github.com/Tehreer/SheenBidi/archive/refs/tags/v3.0.0.tar.gz 86c56014034739ba39a24c23eb00323b0bf6f737354f665786015fca842af786]
	[libunibreak-8.0 https://github.com/adah1972/libunibreak/releases/download/libunibreak_8_0/libunibreak-8.0.tar.gz 9c4fad6e517338a098373acc9f35579ae2c325e6446666fb9ac2666ba15ceba4]
	[SDL3-3.4.18 https://github.com/libsdl-org/SDL/releases/download/release-3.4.18/SDL3-3.4.18.tar.gz 9c75cf16330322c217dedd2e0609f1124f1b54b8633e763467b4684d0f4334a3]
]
const libs = [harfbuzz freetype sheenbidi unibreak resvg_ffi SDL3]

const mac = $nu.os-info.name == macos
const cache = if $mac { ".cache" } else { $".cache/($nu.os-info.name)" }

def place [out: string] {
	let archives = $libs | each {|l| $"($out)/lib($l).a" } | append $"($cache)/accesskit/libaccesskit.a"
	if $mac {
		let tmp = $"../dui/libdui.a.($nu.pid)"
		^libtool -static -no_warning_for_no_symbols -o $tmp ...$archives e> /dev/null
		mv -f $tmp ../dui/libdui.a
	} else {
		let lib = $"../dui/libdui_($nu.os-info.name).a"
		let tmp = $"($lib).($nu.pid)"
		[$"create ($tmp)" ...($archives | each {|a| $"addlib ($a)" }) save end] | str join "\n" | ^ar -M
		mv -f $tmp $lib
	}
}

def publish [out: string, shared: string] {
	mkdir $shared
	for l in $libs {
		cp $"($out)/lib($l).a" $"($shared)/lib($l).a.($nu.pid)"
		mv -f $"($shared)/lib($l).a.($nu.pid)" $"($shared)/lib($l).a"
	}
}

def archive [out: string, name: string, objs: list<string>] {
	rm -f $"($out)/lib($name).a"
	^ar rcs $"($out)/lib($name).a" ...$objs
}

def main [] {
	cd $env.FILE_PWD
	let out = $env.PWD | path join (if $mac { "../build/lib" } else { $"../build/($nu.os-info.name)/lib" }) | path expand
	^./accesskit.nu

	if (which cargo | is-empty) { error make {msg: "cargo not found (install rustup: https://rustup.rs)"} }
	if (which cmake | is-empty) { error make {msg: "cmake not found (brew install cmake)"} }

	let inputs = ["build.nu" ...(glob config/* | sort) ...(glob resvg_ffi/** --no-dir --exclude [target/**] | sort)]
	let cc_version = ^cc --version | lines | first
	let stamp = [...($inputs | each {|f| open --raw $f | into binary }) ($"($cc_version)\n" | into binary)] | bytes collect | hash sha256
	let shared = ($env.LIBS_CACHE? | default /tmp/dui/libs) | path join $stamp

	let complete = $libs | all {|l| $"($out)/lib($l).a" | path exists }
	let cached = $libs | all {|l| $"($shared)/lib($l).a" | path exists }
	let built = ($"($out)/stamp" | path exists) and (open --raw $"($out)/stamp" | decode utf-8 | str trim) == $stamp
	if $complete and $built {
		if not $cached { publish $out $shared }
		place $out
		return
	}
	if $cached {
		mkdir $out
		for l in $libs { cp $"($shared)/lib($l).a" $"($out)/" }
		$stamp | save -f $"($out)/stamp"
		place $out
		return
	}

	mkdir .cache/src
	for s in $sources {
		if ($".cache/src/($s.name)" | path exists) { continue }
		let file = $".cache/($s.url | path basename)"
		if not ($file | path exists) or (open --raw $file | hash sha256) != $s.sum {
			print $"fetching ($s.url)"
			^curl -fsSL --retry 3 -o $"($file).part" $s.url
			mv -f $"($file).part" $file
		}
		let got = open --raw $file | hash sha256
		if $got != $s.sum { error make {msg: $"($file): sha256 ($got), want ($s.sum)"} }
		^tar -xf $file -C .cache/src
	}
	let src = $env.PWD | path join .cache/src
	let config = $env.PWD | path join config

	let obj = $env.PWD | path join $"($cache)/obj"
	rm -rf $obj
	mkdir $obj $out
	let cflags = [-c -O2 -DNDEBUG -w] ++ (if $mac { [-Wno-everything -mmacosx-version-min=13.0] } else { [-fPIC] })

	# HarfBuzz as its amalgamation, single threaded; FreeType draws the outlines, so no hb draw/paint.
	let hb_flags = [-DHB_NO_MT -DHB_NO_SETLOCALE -DHB_NO_GETENV -DHB_NO_OPEN -DHB_NO_MMAP -DHB_NO_ATEXIT
		-DHB_DISABLE_DEPRECATED -DHB_NO_BUFFER_MESSAGE -DHB_NO_BUFFER_SERIALIZE -DHB_NO_BUFFER_VERIFY
		-DHB_NO_DRAW -DHB_NO_PAINT -DHB_NO_FACE_COLLECT_UNICODES -DHB_NO_LAYOUT_COLLECT_GLYPHS
		-DHB_NO_LAYOUT_UNUSED -DHB_NO_MATH -DHB_NO_META -DHB_NO_NAME -DHB_NO_OT_FONT_GLYPH_NAMES -DHB_NO_STYLE
		-DHB_NO_VERTICAL -DHB_NO_SUBSET_DEPEND]
	mut units = [[name args]; [hb_harfbuzz [-x c++ -std=c++17 -fno-exceptions -fno-rtti ...$hb_flags $"($src)/harfbuzz-15.1.0/src/harfbuzz.cc"]]]

	# FreeType: TrueType, CFF/CFF2 and variations, unhinted (config/ft_options.h), memory streams only.
	let ft = $"($src)/freetype-2.15.0"
	for f in [base/ftsystem base/ftinit base/ftdebug base/ftbase base/ftbitmap base/ftmm truetype/truetype cff/cff psaux/psaux psnames/psnames sfnt/sfnt smooth/smooth] {
		$units = $units | append {name: $"ft_($f | path basename)", args: [-DFT2_BUILD_LIBRARY '-DFT_CONFIG_OPTIONS_H=<ft_options.h>' '-DFT_CONFIG_MODULES_H=<ft_modules.h>' $"-I($config)" $"-I($ft)/include" $"($ft)/src/($f).c"]}
	}

	let sb = $"($src)/SheenBidi-3.0.0"
	$units = $units | append {name: sb_sheenbidi, args: [-DSB_CONFIG_UNITY $"-I($sb)/Headers" $"-I($sb)/Source" $"($sb)/Source/SheenBidi.c"]}

	for f in [unibreakbase unibreakdef linebreak linebreakdata linebreakdef eastasianwidthdef emojidef graphemebreak wordbreak] {
		$units = $units | append {name: $"ub_($f)", args: [$"($src)/libunibreak-8.0/src/($f).c"]}
	}

	let resvg_ffi_target = $env.PWD | path join $"($cache)/resvg_ffi"
	let sdl_build = $env.PWD | path join $"($cache)/sdl3"
	rm -rf $sdl_build
	let jobs = [
		{||
			cd resvg_ffi
			with-env {MACOSX_DEPLOYMENT_TARGET: "13.0", CARGO_TARGET_DIR: $resvg_ffi_target} {
				^cargo build --quiet --release --locked
			}
		}
		{||
			(^cmake -S $"($src)/SDL3-3.4.18" -B $sdl_build -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0
				-DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
				-DCMAKE_POSITION_INDEPENDENT_CODE=ON o> /dev/null)
			^cmake --build $sdl_build -j o> /dev/null
		}
	] ++ ($units | each {|u| {|| ^cc ...$cflags ...$u.args -o $"($obj)/($u.name).o" } })
	$jobs | par-each --threads ($jobs | length) {|job| do $job } | ignore

	archive $out harfbuzz (glob $"($obj)/hb_*.o" | sort)
	archive $out freetype (glob $"($obj)/ft_*.o" | sort)
	archive $out sheenbidi (glob $"($obj)/sb_*.o" | sort)
	archive $out unibreak (glob $"($obj)/ub_*.o" | sort)
	cp $"($sdl_build)/libSDL3.a" $"($out)/libSDL3.a"
	# resvg's copy of Rust's std would clash with AccessKit's, so only its entry points stay global.
	if $mac {
		let objs = $"($resvg_ffi_target)/objs"
		rm -rf $objs
		mkdir $objs
		do { cd $objs; ^ar x $"($resvg_ffi_target)/release/libresvg_ffi.a" }
		# -S: without it the debug map points dsymutil at objs/, which warns once the cache moves.
		(^ld -r -S -platform_version macos 13.0 13.0 -o $"($resvg_ffi_target)/resvg_ffi.o" -exported_symbol _resvg_ffi_parse
			-exported_symbol _resvg_ffi_render -exported_symbol _resvg_ffi_free ...(glob $"($objs)/*.o" | sort))
		archive $out resvg_ffi [$"($resvg_ffi_target)/resvg_ffi.o"]
	} else {
		let o = $"($resvg_ffi_target)/resvg_ffi.o"
		^ld -r -o $o --whole-archive $"($resvg_ffi_target)/release/libresvg_ffi.a"
		(^objcopy -w --keep-global-symbol=resvg_ffi_parse --keep-global-symbol=resvg_ffi_render
			--keep-global-symbol=resvg_ffi_free $o)
		archive $out resvg_ffi [$o]
	}

	$stamp | save -f $"($out)/stamp"
	publish $out $shared
	place $out
	ls ($"($out)/*.a" | into glob) | select name size | print
}
