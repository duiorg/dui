package video_test

import dui "../../dui"
import NS "core:sys/darwin/Foundation"
import MTL "vendor:darwin/Metal"

// The scene's own GPU drawing, with one buffer rewritten each frame as real scenes do. A frame
// still on the GPU when the next one is written would come out wrong.
SOURCE :: `
#include <metal_stdlib>
using namespace metal;
struct V { float4 pos [[position]]; float x; };
vertex V vs(uint id [[vertex_id]]) {
	float2 p = float2((id << 1) & 2, id & 2);
	V v;
	v.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
	v.x = p.x;
	return v;
}
fragment float4 fs(V v [[stage_in]], constant float &phase [[buffer(0)]]) {
	return v.x < phase ? float4(phase, 1.0 - phase, 0.4, 1.0) : float4(0.0, 0.0, 0.0, 0.5);
}
`

Stripe :: struct {
	phase:    f32,
	pipeline: ^MTL.RenderPipelineState,
	buffer:   ^MTL.Buffer,
}

stripes: Stripe

stripe :: proc(ui: ^dui.UI, t: f64) {
	stripes.phase = f32(t / SECONDS)
	dui.gpu_box(ui, {width = dui.fixed(592), height = dui.fixed(24)}, stripe_prepare, &stripes)
}

stripe_prepare :: proc(gpu: ^dui.Gpu_Region, s: ^Stripe) -> bool {
	if s.pipeline == nil {
		device := (^MTL.Device)(gpu.device)
		library, _ := device->newLibraryWithSource(NS.AT(SOURCE), nil)
		assert(library != nil, "stripe: shader")
		descriptor := MTL.RenderPipelineDescriptor.alloc()->init()
		defer descriptor->release()
		descriptor->setVertexFunction(library->newFunctionWithName(NS.AT("vs")))
		descriptor->setFragmentFunction(library->newFunctionWithName(NS.AT("fs")))
		descriptor->colorAttachments()->objectAtIndexedSubscript(0)->setPixelFormat(
			MTL.PixelFormat(gpu.format),
		)
		s.pipeline, _ = device->newRenderPipelineStateWithDescriptor(descriptor)
		assert(s.pipeline != nil, "stripe: pipeline")
		s.buffer = device->newBufferWithLength(size_of(f32), {})
	}
	s.buffer->contentsAsSlice([]f32)[0] = s.phase

	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	attachment := pass->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setTexture((^MTL.Texture)(gpu.texture))
	attachment->setLoadAction(.Clear)
	attachment->setStoreAction(.Store)

	encoder := (^MTL.CommandBuffer)(gpu.command_buffer)->renderCommandEncoderWithDescriptor(pass)
	encoder->setRenderPipelineState(s.pipeline)
	encoder->setFragmentBuffer(s.buffer, 0, 0)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()
	return true
}
