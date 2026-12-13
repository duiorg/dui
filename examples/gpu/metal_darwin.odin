package gpu

import NS "core:sys/darwin/Foundation"
import "libs:dui"
import MTL "vendor:darwin/Metal"

// The rings in Metal, on dui's Metal device.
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

Pipeline :: ^MTL.RenderPipelineState

ns :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

make_pipeline :: proc(gpu: ^dui.Gpu_Region) -> Pipeline {
	device := (^MTL.Device)(gpu.device)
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
	descriptor->colorAttachments()->objectAtIndexedSubscript(0)->setPixelFormat(
		MTL.PixelFormat(gpu.format),
	)
	pipeline, _ := device->newRenderPipelineStateWithDescriptor(descriptor)
	return pipeline
}

record :: proc(gpu: ^dui.Gpu_Region, pipeline: Pipeline, uniforms: ^Uniforms) {
	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	attachment := pass->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setTexture((^MTL.Texture)(gpu.texture))
	attachment->setLoadAction(.DontCare)
	attachment->setStoreAction(.Store)

	encoder := (^MTL.CommandBuffer)(gpu.command_buffer)->renderCommandEncoderWithDescriptor(pass)
	encoder->setRenderPipelineState(pipeline)
	encoder->setFragmentBytes(uniforms, size_of(Uniforms), 0)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()
}
