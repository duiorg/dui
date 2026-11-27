#!/usr/bin/env nu

def main [example: string, out?: string, mode = "-o:speed"] {
	if (which wasm-ld | is-empty) {
		let lld = try { ^brew --prefix lld@22 e> /dev/null | str trim } catch { "/opt/homebrew/opt/lld@22" }
		$env.PATH = ($env.PATH | prepend $"($lld)/bin")
	}
	let out = $out | default $"build/web/($example)"
	mkdir $"($out)/fonts"
	^odin build $"examples/($example)" -target:js_wasm32 -collection:libs=build/dist -vet $mode $"-out:($out)/app.wasm"
	let root = ^odin root | str trim
	cp $"($root)/core/sys/wasm/js/odin.js" build/dist/dui/web/dui.js build/dist/dui/web/index.html $"($out)/"
	cp ...(glob examples/gallery/assets/*.ttf) $"($out)/fonts/"
	print $out
}
