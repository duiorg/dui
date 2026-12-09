#+build !darwin
package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"

// Yellow where x < 36 and y < 10 in the region's texture, transparent elsewhere. The SPIR-V
// comes from region.vert and region.frag (scripts/spirv.nu), the DXIL from region.hlsl
// (scripts/dxil.nu), in the formats dui's device is made for (dui/gpu_sdl.odin).
Region_Code :: struct {
	format:           sdl.GPUShaderFormat,
	vertex, fragment: string,
	entry:            [2]cstring,
}

when ODIN_OS == .Windows {
	REGION_DXIL :: Region_Code {
		{.DXIL},
		#load("region.vert.dxil", string),
		#load("region.frag.dxil", string),
		{"vs", "fs"},
	}
	when #exists("region.vert.spv") && #exists("region.frag.spv") {
		REGION_SHADERS :: [?]Region_Code {
			REGION_DXIL,
			{
				{.SPIRV},
				#load("region.vert.spv", string),
				#load("region.frag.spv", string),
				{"main", "main"},
			},
		}
	} else {
		REGION_SHADERS :: [?]Region_Code{REGION_DXIL}
	}
} else {
	REGION_SHADERS :: [?]Region_Code {
		{
			{.SPIRV},
			#load("region.vert.spv", string),
			#load("region.frag.spv", string),
			{"main", "main"},
		},
	}
}

Region_Pipeline :: ^sdl.GPUGraphicsPipeline

region_pipeline :: proc(device: dui.Native_Device, format: dui.Native_Format) -> Region_Pipeline {
	shader :: proc(
		device: ^sdl.GPUDevice,
		code: Region_Code,
		stage: sdl.GPUShaderStage,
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
			},
		)
	}
	supported := sdl.GetGPUShaderFormats(device)
	code: Region_Code
	for c in REGION_SHADERS {
		if c.format <= supported {
			code = c
			break
		}
	}
	if code.format == {} do return nil
	vertex := shader(device, code, .VERTEX)
	fragment := shader(device, code, .FRAGMENT)
	defer sdl.ReleaseGPUShader(device, vertex)
	defer sdl.ReleaseGPUShader(device, fragment)

	target := sdl.GPUColorTargetDescription {
		format = format,
	}
	return sdl.CreateGPUGraphicsPipeline(
		device,
		{
			vertex_shader = vertex,
			fragment_shader = fragment,
			primitive_type = .TRIANGLELIST,
			target_info = {color_target_descriptions = &target, num_color_targets = 1},
		},
	)
}

region_pipeline_free :: proc(device: dui.Native_Device, pipeline: Region_Pipeline) {
	sdl.ReleaseGPUGraphicsPipeline(device, pipeline)
}

region_record :: proc(gpu: ^dui.Gpu_Region, pipeline: Region_Pipeline) {
	target := sdl.GPUColorTargetInfo {
		texture  = gpu.texture,
		load_op  = .CLEAR,
		store_op = .STORE,
	}
	pass := sdl.BeginGPURenderPass(gpu.command_buffer, &target, 1, nil)
	sdl.BindGPUGraphicsPipeline(pass, pipeline)
	sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0)
	sdl.EndGPURenderPass(pass)
}
