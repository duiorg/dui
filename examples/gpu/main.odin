package gpu

import NS "core:sys/darwin/Foundation"
import "libs:dui"
import sdl "libs:dui/libs/sdl3"
import MTL "vendor:darwin/Metal"

// A region drawn with the app's own Metal pipeline and shader; dui draws its UI around and over it.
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
	pipeline:   ^MTL.RenderPipelineState,
}

ns :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

make_pipeline :: proc(device: ^MTL.Device, format: MTL.PixelFormat) -> ^MTL.RenderPipelineState {
	library, _ := device->newLibraryWithSource(ns(SHADER), nil)
	if library == nil do return nil
	defer library->release()

	vertex := library->newFunctionWithName(ns("vs"))
	fragment := library->newFunctionWithName(ns("fs"))
	defer vertex->release()
	defer fragment->release()

	descriptor := MTL.RenderPipelineDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setVertexFunction(vertex)
	descriptor->setFragmentFunction(fragment)
	descriptor->colorAttachments()->objectAtIndexedSubscript(0)->setPixelFormat(format)
	pipeline, _ := device->newRenderPipelineStateWithDescriptor(descriptor)
	return pipeline
}

// Runs before dui draws the frame, on dui's Metal device and command buffer. Draws when the
// texture is new or while animating.
prepare :: proc(gpu: ^dui.Gpu_Region, state: ^State) -> bool {
	// A new device generation: the old pipeline went with the old device.
	if state.generation != gpu.generation {
		state.generation = gpu.generation
		state.pipeline = make_pipeline((^MTL.Device)(gpu.device), MTL.PixelFormat(gpu.format))
	}
	if state.pipeline == nil || !(gpu.fresh || state.animate) do return false

	uniforms := struct {
		size: [2]f32,
		time: f32,
		_:    f32,
	}{{f32(gpu.size.x), f32(gpu.size.y)}, f32(sdl.GetTicks()) / 1000, 0}

	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	attachment := pass->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setTexture((^MTL.Texture)(gpu.texture))
	attachment->setLoadAction(.DontCare)
	attachment->setStoreAction(.Store)

	encoder := (^MTL.CommandBuffer)(gpu.command_buffer)->renderCommandEncoderWithDescriptor(pass)
	encoder->setRenderPipelineState(state.pipeline)
	encoder->setFragmentBytes(&uniforms, size_of(uniforms), 0)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()
	return state.animate
}

draw :: proc(ui: ^dui.UI, rect: dui.Rect, state: ^State) {
	dui.region_gpu(ui, prepare, state)
}

app :: proc(ui: ^dui.UI, state: ^State) {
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
