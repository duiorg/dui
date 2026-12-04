#!/usr/bin/env nu
# Generates dui/gpu.vert.spv and dui/gpu.frag.spv, the SPIR-V shaders the SDL GPU host uses with
# Vulkan, from gpu.wgsl: naga writes GLSL, which combines each texture with its sampler as SDL's
# Vulkan backend binds them, then glslang compiles it after the resources get SDL's sets: the
# vertex uniform at set 1; in the fragment stage the textures (the ramp, then the slots) from set 2
# binding 0, then the glyph storage. Also compiles the GPU test's region shader (tests/gpu).
# Needs naga and glslangValidator, so it runs in the Linux image (tests/linux/test.nu); the
# outputs aren't committed.

def main [] {
	cd ($env.FILE_PWD | path join ..)
	let tmp = mktemp -d
	try {
		for stage in [vert frag] {
			let entry = if $stage == vert { "vs" } else { "fs" }
			let glsl = $"($tmp)/gpu.($stage)"
			^naga --keep-coordinate-space --entry-point $entry --profile core450 dui/gpu.wgsl $glsl
			let fixed = open --raw $glsl | lines | each {|l| if $stage == vert { vertex_line $l } else { fragment_line $l } }
			($fixed | str join "\n") + "\n" | save -f $glsl
			^glslangValidator -V --quiet -S $stage -o $"dui/gpu.($stage).spv" $glsl
			^glslangValidator -V --quiet -S $stage -o $"tests/gpu/region.($stage).spv" $"tests/gpu/region.($stage)"
		}
	} finally {
		rm -rf $tmp
	}
}

def vertex_line [line: string] {
	if ($line | str contains "_group_0_binding_0_vs;") {
		$line | str replace "layout(std140)" "layout(std140, set = 1, binding = 0)"
	} else if ($line | str contains "gl_VertexID") {
		$line | str replace "gl_VertexID" "gl_VertexIndex"
	} else if ($line =~ '_group_\d+_binding_\d+_vs') and ($line =~ '^(layout|uniform)') {
		error make {msg: $"unbound resource: ($line)"}
	} else {
		$line
	}
}

def fragment_line [line: string] {
	let found = $line | parse --regex '^(?:layout\(std430\) readonly buffer .*|uniform sampler2D) .*_group_0_binding_(?<n>\d+)_fs'
	if ($found | is-empty) { return $line }
	let n = $found.0.n | into int
	if ($line | str starts-with "uniform sampler2D") {
		$"layout\(set = 2, binding = ($n - 2)\) ($line)"
	} else {
		$line | str replace "layout(std430)" $"layout\(std430, set = 2, binding = ($n - 2)\)"
	}
}
