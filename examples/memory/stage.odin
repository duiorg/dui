// Instanced boxes with depth and 4x MSAA, drawn into a dui gpu_box.
package memory

import "core:math"
import la "core:math/linalg"
import NS "core:sys/darwin/Foundation"
import "libs:dui"
import MTL "vendor:darwin/Metal"

SHADERS := #load("box.metal", string)
MAX_INSTANCES :: 8192
SAMPLES :: 4

Instance :: struct {
	pos, size, color: [4]f32,
}

// How box.metal shades a box.
Kind :: enum {
	Plain,
	Floor,
	Glow,
	Silicon,
	Board,
	Metal,
	Package,
	Cell,
}

Uniforms :: struct {
	view_proj: matrix[4, 4]f32,
	eye:       [4]f32,
}

Stage :: struct {
	solid, clear_ones: [dynamic]Instance, // see-through ones are drawn last
	view_proj:         matrix[4, 4]f32,
	eye:               [3]f32,
	pipeline:          ^MTL.RenderPipelineState,
	write_depth, test: ^MTL.DepthStencilState,
	color, depth:      ^MTL.Texture,
	buffer:            ^MTL.Buffer,
}

stage: Stage

box :: proc(pos, size: [3]f32, color: u32, alpha: f32 = 1, glow: f32 = 0, kind := Kind.Plain) {
	if alpha <= 0.003 do return

	rgb := [3]f32{f32(color >> 16 & 0xff), f32(color >> 8 & 0xff), f32(color & 0xff)} / 255
	instance := Instance {
		{pos.x, pos.y, pos.z, f32(kind)},
		{size.x, size.y, size.z, glow},
		{rgb.r, rgb.g, rgb.b, min(alpha, 1)},
	}
	if alpha < 0.999 || kind == .Glow {
		append(&stage.clear_ones, instance)
	} else {
		append(&stage.solid, instance)
	}
}

halo :: proc(pos: [3]f32, radius: f32, color: u32, alpha: f32) {
	box({pos.x, 0.56, pos.z}, {radius * 2, 0.02, radius * 2}, color, alpha, 0, .Glow)
}

camera_set :: proc(eye, target: [3]f32) {
	view := la.matrix4_look_at_f32(eye, target, {0, 1, 0})
	proj := la.matrix4_perspective_f32(math.to_radians(f32(38)), 16.0 / 9.0, 0.5, 200)
	// Centres the view in the room right of the code panel.
	shift := matrix[4, 4]f32{
		1, 0, 0, VIEW_SHIFT,
		0, 1, 0, 0,
		0, 0, 1, 0,
		0, 0, 0, 1,
	}
	stage.view_proj = shift * proj * view
	stage.eye = eye
}

// World position to pixels of the 1920x1080 frame.
project :: proc(p: [3]f32) -> [2]f32 {
	clip := stage.view_proj * [4]f32{p.x, p.y, p.z, 1}
	return {(clip.x / clip.w + 1) * 960, (1 - clip.y / clip.w) * 540}
}

@(private = "file")
ns :: proc(text: string) -> ^NS.String {
	return NS.String.alloc()->initWithOdinString(text)->autorelease()
}

@(private = "file")
multisampled :: proc(device: ^MTL.Device, format: MTL.PixelFormat, size: [2]u32) -> ^MTL.Texture {
	descriptor := MTL.TextureDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setTextureType(._2DMultisample)
	descriptor->setSampleCount(SAMPLES)
	descriptor->setPixelFormat(format)
	descriptor->setWidth(NS.UInteger(size.x))
	descriptor->setHeight(NS.UInteger(size.y))
	descriptor->setUsage({.RenderTarget})
	descriptor->setStorageMode(.Private)
	return device->newTextureWithDescriptor(descriptor)
}

@(private = "file")
depth_state :: proc(device: ^MTL.Device, write: bool) -> ^MTL.DepthStencilState {
	descriptor := MTL.DepthStencilDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setDepthCompareFunction(.LessEqual)
	descriptor->setDepthWriteEnabled(NS.BOOL(write))
	return device->newDepthStencilStateWithDescriptor(descriptor)
}

@(private = "file")
setup :: proc(s: ^Stage, device: ^MTL.Device, format: MTL.PixelFormat, size: [2]u32) {
	library, error := device->newLibraryWithSource(ns(SHADERS), nil)
	if library == nil do panic(error->localizedDescription()->odinString())

	descriptor := MTL.RenderPipelineDescriptor.alloc()->init()
	defer descriptor->release()
	descriptor->setVertexFunction(library->newFunctionWithName(ns("box_vs")))
	descriptor->setFragmentFunction(library->newFunctionWithName(ns("box_fs")))
	descriptor->setRasterSampleCount(SAMPLES)
	descriptor->setDepthAttachmentPixelFormat(.Depth32Float)
	attachment := descriptor->colorAttachments()->objectAtIndexedSubscript(0)
	attachment->setPixelFormat(format)
	attachment->setBlendingEnabled(true)
	attachment->setSourceRGBBlendFactor(.One)
	attachment->setSourceAlphaBlendFactor(.One)
	attachment->setDestinationRGBBlendFactor(.OneMinusSourceAlpha)
	attachment->setDestinationAlphaBlendFactor(.OneMinusSourceAlpha)
	state, pipeline_error := device->newRenderPipelineStateWithDescriptor(descriptor)
	assert(pipeline_error == nil, "memory: pipeline")

	s.pipeline = state
	s.write_depth = depth_state(device, true)
	s.test = depth_state(device, false)
	s.color = multisampled(device, format, size)
	s.depth = multisampled(device, .Depth32Float, size)
	s.buffer = device->newBufferWithLength(MAX_INSTANCES * size_of(Instance), {})
}

stage_prepare :: proc(gpu: ^dui.Gpu_Region, s: ^Stage) -> bool {
	device := (^MTL.Device)(gpu.device)
	if s.pipeline == nil do setup(s, device, MTL.PixelFormat(gpu.format), gpu.size)

	solid := len(s.solid)
	total := solid + len(s.clear_ones)
	assert(total <= MAX_INSTANCES, "memory: too many boxes")
	contents := s.buffer->contentsAsSlice([]Instance)
	copy(contents, s.solid[:])
	copy(contents[solid:], s.clear_ones[:])

	pass := MTL.RenderPassDescriptor.alloc()->init()
	defer pass->release()
	color := pass->colorAttachments()->objectAtIndexedSubscript(0)
	color->setTexture(s.color)
	color->setResolveTexture((^MTL.Texture)(gpu.texture))
	color->setLoadAction(.Clear)
	color->setStoreAction(.MultisampleResolve)
	color->setClearColor({0.027, 0.031, 0.055, 1})
	depth := pass->depthAttachment()
	depth->setTexture(s.depth)
	depth->setLoadAction(.Clear)
	depth->setStoreAction(.DontCare)
	depth->setClearDepth(1)

	encoder := (^MTL.CommandBuffer)(gpu.command_buffer)->renderCommandEncoderWithDescriptor(pass)
	encoder->setRenderPipelineState(s.pipeline)
	encoder->setDepthStencilState(s.write_depth)
	encoder->setVertexBuffer(s.buffer, 0, 0)
	uniforms := Uniforms{s.view_proj, {s.eye.x, s.eye.y, s.eye.z, 1}}
	encoder->setVertexBytes(&uniforms, size_of(uniforms), 1)
	if solid > 0 {
		encoder->drawPrimitives(.Triangle, 0, 36, NS.UInteger(solid))
	}
	if total > solid {
		encoder->setDepthStencilState(s.test)
		encoder->setVertexBufferOffset(NS.UInteger(solid * size_of(Instance)), 0)
		encoder->drawPrimitives(.Triangle, 0, 36, NS.UInteger(total - solid))
	}
	encoder->endEncoding()
	return true
}
