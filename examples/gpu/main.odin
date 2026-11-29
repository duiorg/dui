package gpu

import "libs:dui"
import sdl "libs:dui/libs/sdl3"

// A region drawn with the app's own pipeline and shader; dui draws its UI around and over it.
SHADER :: `
#include <metal_stdlib>
using namespace metal;
struct V { float4 pos [[position]]; };
struct U { float2 size; float time; };
vertex V vs(uint id [[vertex_id]]) {
	float2 p = float2((id << 1) & 2, id & 2);
	V v;
	v.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
	return v;
}
fragment float4 fs(V v [[stage_in]], constant U &u [[buffer(0)]]) {
	float2 p = (v.pos.xy - u.size * 0.5) / u.size.y;
	float rings = 0.5 + 0.5 * sin(length(p) * 40.0 - u.time * 3.0);
	float3 color = mix(float3(0.10, 0.12, 0.30), float3(0.30, 0.75, 0.95), rings);
	return float4(color, 1.0);
}
`

State :: struct {
	animate:    bool,
	generation: u32,
	pipeline:   ^sdl.GPUGraphicsPipeline,
}

make_pipeline :: proc(device: ^sdl.GPUDevice, format: sdl.GPUTextureFormat) -> ^sdl.GPUGraphicsPipeline {
	shader :: proc(
		device: ^sdl.GPUDevice,
		entry: cstring,
		stage: sdl.GPUShaderStage,
		uniforms: u32,
	) -> ^sdl.GPUShader {
		code := SHADER
		info := sdl.GPUShaderCreateInfo {
			code_size           = len(code),
			code                = raw_data(code),
			entrypoint          = entry,
			format              = {.MSL},
			stage               = stage,
			num_uniform_buffers = uniforms,
		}
		return sdl.CreateGPUShader(device, info)
	}
	vertex := shader(device, "vs", .VERTEX, 0)
	fragment := shader(device, "fs", .FRAGMENT, 1)
	defer sdl.ReleaseGPUShader(device, vertex)
	defer sdl.ReleaseGPUShader(device, fragment)

	target := sdl.GPUColorTargetDescription {
		format = format,
	}
	info := sdl.GPUGraphicsPipelineCreateInfo {
		vertex_shader = vertex,
		fragment_shader = fragment,
		primitive_type = .TRIANGLELIST,
		target_info = {color_target_descriptions = &target, num_color_targets = 1},
	}
	return sdl.CreateGPUGraphicsPipeline(device, info)
}

// Runs before dui draws the frame. Draws when the texture is new or while animating.
prepare :: proc(gpu: ^dui.Gpu_Region, state: ^State) -> bool {
	// A new device generation: the old pipeline went with the old device.
	if state.generation != gpu.generation {
		state.generation = gpu.generation
		state.pipeline = make_pipeline(gpu.device, gpu.format)
	}
	if state.pipeline == nil || !(gpu.fresh || state.animate) do return false

	uniforms := struct {
		size: [2]f32,
		time: f32,
		_:    f32,
	}{{f32(gpu.size.x), f32(gpu.size.y)}, f32(sdl.GetTicks()) / 1000, 0}
	sdl.PushGPUFragmentUniformData(gpu.command_buffer, 0, &uniforms, size_of(uniforms))

	target := sdl.GPUColorTargetInfo {
		texture  = gpu.texture,
		load_op  = .DONT_CARE,
		store_op = .STORE,
	}
	pass := sdl.BeginGPURenderPass(gpu.command_buffer, &target, 1, nil)
	sdl.BindGPUGraphicsPipeline(pass, state.pipeline)
	sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0)
	sdl.EndGPURenderPass(pass)
	return state.animate
}

draw :: proc(ui: ^dui.Context, rect: dui.Rect, state: ^State) {
	dui.region_gpu(ui, prepare, state)
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Your own GPU work in a region")
		_ = dui.checkbox(ui, "Animate", &state.animate)
		region_box := dui.Box {
			width  = dui.grow(),
			height = dui.grow(),
		}
		if dui.region(ui, region_box, draw, state).hovered {
			dui.tooltip(ui, "Drawn by the app's shader")
		}
		if dui.box(
			ui,
			{
				position = .Absolute,
				anchor = {1, 1},
				pivot = {1, 1},
				offset = {-36, -36},
				padding = dui.all(10),
				fill = {255, 255, 255, 230},
				radius = 8,
			},
		) {
			dui.text(ui, "dui above the region")
		}
	}
}

main :: proc() {
	state := State {
		animate = true,
	}
	dui.run({title = "GPU region", size = {720, 520}}, app, &state)
}
