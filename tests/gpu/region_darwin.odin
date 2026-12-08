package gpu_test

import dui "../../dui"
import NS "core:sys/darwin/Foundation"
import MTL "vendor:darwin/Metal"

// Yellow where x < 36 and y < 10 in the region's texture, transparent elsewhere.
REGION_SOURCE :: `
#include <metal_stdlib>
using namespace metal;
struct V { float4 pos [[position]]; };
vertex V vs(uint id [[vertex_id]]) {
	float2 p = float2((id << 1) & 2, id & 2);
	V v;
	v.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
	return v;
}
fragment float4 fs(V v [[stage_in]]) {
	return (v.pos.x < 36.0 && v.pos.y < 10.0) ? float4(1.0, 1.0, 0.0, 1.0) : float4(0.0);
}
`

Region_Pipeline :: ^MTL.RenderPipelineState

region_pipeline :: proc(device: dui.Native_Device, format: dui.Native_Format) -> Region_Pipeline {
	device := (^MTL.Device)(device)
	source := NS.String.alloc()->initWithOdinString(REGION_SOURCE)
	defer source->release()
	library, _ := device->newLibraryWithSource(source, nil)
	if library == nil do return nil
	defer library->release()

	vs_name := NS.String.alloc()->initWithOdinString("vs")
	fs_name := NS.String.alloc()->initWithOdinString("fs")
	defer vs_name->release()
	defer fs_name->release()
	vertex := library->newFunctionWithName(vs_name)
	fragment := library->newFunctionWithName(fs_name)
	defer vertex->release()
	defer fragment->release()

	descriptor := MTL.RenderPipelineDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setVertexFunction(vertex)
	descriptor->setFragmentFunction(fragment)
	descriptor->colorAttachments()->objectAtIndexedSubscript(0)->setPixelFormat(
		MTL.PixelFormat(format),
	)
	pipeline, _ := device->newRenderPipelineStateWithDescriptor(descriptor)
	return pipeline
}

region_pipeline_free :: proc(device: dui.Native_Device, pipeline: Region_Pipeline) {
	pipeline->release()
}

region_record :: proc(gpu: ^dui.Gpu_Region, pipeline: Region_Pipeline) {
	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	attachment := pass->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setTexture((^MTL.Texture)(gpu.texture))
	attachment->setLoadAction(.Clear)
	attachment->setStoreAction(.Store)
	attachment->setClearColor({0, 0, 0, 0})

	encoder := (^MTL.CommandBuffer)(gpu.command_buffer)->renderCommandEncoderWithDescriptor(pass)
	encoder->setRenderPipelineState(pipeline)
	encoder->drawPrimitives(.Triangle, 0, 3)
	encoder->endEncoding()
}
