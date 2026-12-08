#+build !darwin
package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"

// Yellow where x < 36 and y < 10 in the region's texture, transparent elsewhere. The SPIR-V
// comes from region.vert and region.frag (scripts/spirv.nu).
REGION_VERTEX :: #load("region.vert.spv", string)
REGION_FRAGMENT :: #load("region.frag.spv", string)

Region_Pipeline :: ^sdl.GPUGraphicsPipeline

region_pipeline :: proc(device: dui.Native_Device, format: dui.Native_Format) -> Region_Pipeline {
	shader :: proc(
		device: ^sdl.GPUDevice,
		code: string,
		stage: sdl.GPUShaderStage,
	) -> ^sdl.GPUShader {
		return sdl.CreateGPUShader(
			device,
			{
				code_size = len(code),
				code = raw_data(code),
				entrypoint = "main",
				format = {.SPIRV},
				stage = stage,
			},
		)
	}
	vertex := shader(device, REGION_VERTEX, .VERTEX)
	fragment := shader(device, REGION_FRAGMENT, .FRAGMENT)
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
