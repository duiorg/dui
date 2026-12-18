#!/usr/bin/env nu
# Generates dui/gpu.vert.spv and dui/gpu.frag.spv, the SPIR-V shaders the SDL GPU host uses with
# Vulkan, from gpu.wgsl: naga writes GLSL, which combines each texture with its sampler as SDL's
# Vulkan backend binds them, then glslang compiles it after the resources get SDL's sets: the
# vertex uniform at set 1; in the fragment stage the textures (the ramp, then the slots) from set 2
# binding 0, then the glyph storage. Also compiles the region shaders of the GPU test (tests/gpu)
# and the gpu example.
# naga's GLSL has no binding arrays, so the slots become separate textures picked by a switch.
# Needs naga and glslangValidator (glslang in its Windows release), so it runs in the Linux image
# (tests/linux/test.nu) and on Windows after tests/windows/setup.nu; the outputs aren't committed.

def main [] {
	cd ($env.FILE_PWD | path join ..)
	let glslang = if (which glslangValidator | is-empty) {
		"glslang"
	} else {
		"glslangValidator"
	}
	let tmp = mktemp -d
	try {
		open --raw dui/gpu.wgsl
			| decode utf-8
			| unroll_slots
			| save -f $"($tmp)/gpu.wgsl"
		for stage in [vert frag] {
			let entry = if $stage == vert {
				"vs"
			} else {
				"fs"
			}
			let glsl = $"($tmp)/gpu.($stage)"
			^naga --keep-coordinate-space --entry-point $entry --profile core450 $"($tmp)/gpu.wgsl" $glsl
			let fixed = open --raw $glsl
				| lines
				| each {|line|
					if $stage == vert {
						vertex_line $line
					} else {
						fragment_line $line
					}
				}
			let content = ($fixed | str join "\n") + "\n"
			$content | save -f $glsl
			^$glslang -V --quiet -S $stage -o $"dui/gpu.($stage).spv" $glsl
			^$glslang -V --quiet -S $stage -o $"tests/gpu/region.($stage).spv" $"tests/gpu/region.($stage)"
			^$glslang -V --quiet -S $stage -o $"examples/gpu/rings.($stage).spv" $"examples/gpu/rings.($stage)"
		}
	} finally {
		rm -rf $tmp
	}
}

def unroll_slots [] {
	let text = $in
	let n = $text
		| parse -r 'binding_array<texture_2d<f32>, (?<n>\d+)>'
		| get n
		| first
		| into int
	let decl = $text
		| parse -r '(?<line>@group\(0\) @binding\((?<b>\d+)\) var slots: [^\n]*)'
		| first
	let first = $decl.b | into int
	let textures = 0..<$n
		| each {|i| $"@group\(0\) @binding\(($first + $i)\) var t($i): texture_2d<f32>;" }
		| str join "\n"
	let cases = {|call|
		0..<$n
			| each {|i|
				let label = if $i == $n - 1 {
					'default'
				} else {
					$"case ($i)u"
				}
				$"\t($label): { return ($call | str replace 'SLOT' $"t($i)"); }"
			}
			| str join "\n"
	}
	let sample = 'textureSampleGrad(SLOT, smp, uv, dx, dy)'
	let size = 'vec2f(textureDimensions(SLOT))'
	let out = $text
		| str replace 'enable wgpu_binding_array;' ''
		| str replace $decl.line $textures
		| str replace -ar '@binding\((\d+)\) var<storage' {|binding| $"@binding\((($binding | into int) + $n - 1)\) var<storage" }
		| str replace $"return ($sample | str replace 'SLOT' 'slots[s]');" $"switch s {\n(do $cases $sample)\n\t}"
		| str replace $"return ($size | str replace 'SLOT' 'slots[s]');" $"switch s {\n(do $cases $size)\n\t}"
	if ($out | str contains 'slots') { error make {msg: "slots left in the unrolled shader"} }

	$out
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
