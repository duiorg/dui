#+build !darwin
package gpu

import "libs:dui"
import sdl "libs:dui/libs/sdl3"

// The rings on dui's SDL GPU device, in the format it takes: SPIR-V compiled from rings.vert and
// rings.frag by scripts/spirv.nu, or on Windows also DXIL from rings.hlsl by scripts/dxil.nu.
Code :: struct {
	format:           sdl.GPUShaderFormat,
	vertex, fragment: string,
	entry:            [2]cstring,
}

when ODIN_OS == .Windows {
	DXIL :: Code {
		{.DXIL},
		#load("rings.vert.dxil", string),
		#load("rings.frag.dxil", string),
		{"vs", "fs"},
	}
	when #exists("rings.vert.spv") && #exists("rings.frag.spv") {
		SHADERS :: [?]Code {
			DXIL,
			{
				{.SPIRV},
				#load("rings.vert.spv", string),
				#load("rings.frag.spv", string),
				{"main", "main"},
			},
		}
	} else {
		SHADERS :: [?]Code{DXIL}
	}
} else {
	SHADERS :: [?]Code {
		{
			{.SPIRV},
			#load("rings.vert.spv", string),
			#load("rings.frag.spv", string),
			{"main", "main"},
		},
	}
}

Pipeline :: ^sdl.GPUGraphicsPipeline

make_pipeline :: proc(gpu: ^dui.Gpu_Region) -> Pipeline {
	shader :: proc(
		device: ^sdl.GPUDevice,
		code: Code,
		stage: sdl.GPUShaderStage,
		uniforms: u32,
	) -> ^sdl.GPUShader {
		text := stage == .VERTEX ? code.vertex : code.fragment
		return sdl.CreateGPUShader(
			device,
			{
				code_size = len(text),
				code = raw_data(text),
				entrypoint = code.entry[0 if stage == .VERTEX else 1],
				format = code.format,
				stage = stage,
				num_uniform_buffers = uniforms,
			},
		)
	}
	supported := sdl.GetGPUShaderFormats(gpu.device)
	code: Code
	for c in SHADERS {
		if c.format <= supported {
			code = c
			break
		}
	}
	if code.format == {} do return nil
	vertex := shader(gpu.device, code, .VERTEX, 0)
	fragment := shader(gpu.device, code, .FRAGMENT, 1)
	if vertex == nil || fragment == nil do return nil
	defer sdl.ReleaseGPUShader(gpu.device, vertex)
	defer sdl.ReleaseGPUShader(gpu.device, fragment)

	target := sdl.GPUColorTargetDescription {
		format = gpu.format,
	}
	return sdl.CreateGPUGraphicsPipeline(
		gpu.device,
		{
			vertex_shader = vertex,
			fragment_shader = fragment,
			primitive_type = .TRIANGLELIST,
			target_info = {color_target_descriptions = &target, num_color_targets = 1},
		},
	)
}

record :: proc(gpu: ^dui.Gpu_Region, pipeline: Pipeline, uniforms: ^Uniforms) {
	target := sdl.GPUColorTargetInfo {
		texture  = gpu.texture,
		load_op  = .DONT_CARE,
		store_op = .STORE,
	}
	sdl.PushGPUFragmentUniformData(gpu.command_buffer, 0, uniforms, size_of(Uniforms))
	pass := sdl.BeginGPURenderPass(gpu.command_buffer, &target, 1, nil)
	sdl.BindGPUGraphicsPipeline(pass, pipeline)
	sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0)
	sdl.EndGPURenderPass(pass)
}
