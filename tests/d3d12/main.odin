#+build windows
// Draws with dui's Direct3D 12 shaders (dui/gpu.*.dxil) through SDL_GPU, the way gpu_sdl.odin
// does, into an offscreen texture and checks its pixels: solid, blended, image, gradient ramp and
// paint (glyph storage) fills. Standalone, with vendor:sdl3, so it runs without building dui.
// Without a GPU it runs on WARP: Windows 11 24H2's own WARP (10.0.26100.1 to .9711) crashes or
// hangs on dui's fragment shader; WARP 1.0.23 (NuGet Microsoft.Direct3D.WARP) draws it, but only
// in a process of the machine's own architecture (not x64 emulated on ARM64), from the
// d3d10warp.dll that DUI_WARP names (tests/windows/test.nu --d3d12 sets it).
//   odin run tests/d3d12 -vet -out:build/d3d12.exe   (writes build/d3d12.png)
package d3d12_test

import "core:fmt"
import "core:image"
import "core:image/png"
import "core:os"
import win "core:sys/windows"
import sdl "vendor:sdl3"

VERT :: #load("../../dui/gpu.vert.dxil", string)
FRAG :: #load("../../dui/gpu.frag.dxil", string)

SLOTS :: 15
W :: 128
H :: 96

// dui's Instance (dui/gpu_batch.odin) and its vertex attributes (dui/gpu.odin).
Instance :: struct {
	rect, radii, clip, clip_radii, uv: [4]f32,
	color0, color1:                    [4]u8,
	params:                            [4]f32,
	meta:                              [4]u8,
	extra:                             [2]u16,
	xform, clip_xform, outer:          [4]f32,
	radii_y, clip_radii_y:             [4]f32,
}
#assert(size_of(Instance) == 192)

ATTRIBS := [?]sdl.GPUVertexAttribute {
	{0, 0, .FLOAT4, u32(offset_of(Instance, rect))},
	{1, 0, .FLOAT4, u32(offset_of(Instance, radii))},
	{2, 0, .FLOAT4, u32(offset_of(Instance, clip))},
	{3, 0, .FLOAT4, u32(offset_of(Instance, clip_radii))},
	{4, 0, .FLOAT4, u32(offset_of(Instance, uv))},
	{5, 0, .UBYTE4_NORM, u32(offset_of(Instance, color0))},
	{6, 0, .UBYTE4_NORM, u32(offset_of(Instance, color1))},
	{7, 0, .FLOAT4, u32(offset_of(Instance, params))},
	{8, 0, .UBYTE4, u32(offset_of(Instance, meta))},
	{9, 0, .USHORT2, u32(offset_of(Instance, extra))},
	{10, 0, .FLOAT4, u32(offset_of(Instance, xform))},
	{11, 0, .FLOAT4, u32(offset_of(Instance, clip_xform))},
	{12, 0, .FLOAT4, u32(offset_of(Instance, outer))},
	{13, 0, .FLOAT4, u32(offset_of(Instance, radii_y))},
	{14, 0, .FLOAT4, u32(offset_of(Instance, clip_radii_y))},
}

Check :: struct {
	name: string,
	x, y: int,
	want: [4]u8,
}

CHECKS :: [?]Check {
	{"clear", 2, 2, {0, 0, 0, 255}},
	{"solid", 14, 14, {255, 0, 0, 255}},
	{"blend", 40, 40, {127, 128, 0, 255}},
	{"image slot 3, top left", 89, 9, {0, 0, 255, 255}},
	{"image slot 3, bottom right", 118, 38, {255, 0, 255, 255}},
	{"gradient ramp", 14, 76, {0, 255, 255, 255}},
	{"paint record in bands", 100, 76, {255, 128, 0, 255}},
}

main :: proc() {
	if !sdl.Init({.VIDEO}) do fail("SDL_Init")
	// The WARP DUI_WARP names, as dui's test builds load it (dui/platform_windows.odin).
	if warp := os.get_env("DUI_WARP", context.temp_allocator); warp != "" {
		if win.LoadLibraryW(win.utf8_to_wstring(warp)) == nil {
			code := win.GetLastError()
			fmt.eprintfln("DUI_WARP: LoadLibraryW(%s) failed with Windows error %d", warp, code)
			os.exit(1)
		}
	}

	device := sdl.CreateGPUDevice({.DXIL}, false, nil)
	if device == nil do fail("SDL_CreateGPUDevice")
	name := sdl.GetStringProperty(
		sdl.GetGPUDeviceProperties(device),
		sdl.PROP_GPU_DEVICE_NAME_STRING,
		"?",
	)
	fmt.printfln(
		"SDL %d, driver %s, device %s",
		sdl.GetVersion(),
		sdl.GetGPUDeviceDriver(device),
		name,
	)

	vs := shader(device, VERT, .VERTEX, 0, 1, 0)
	fs := shader(device, FRAG, .FRAGMENT, SLOTS + 1, 1, 2)
	pipeline := create_pipeline(device, vs, fs)

	target := texture(device, W, H, {.COLOR_TARGET, .SAMPLER})
	ramp := texture(device, 1, 1, {.SAMPLER})
	empty := texture(device, 1, 1, {.SAMPLER})
	picture := texture(device, 2, 2, {.SAMPLER})
	sampler := sdl.CreateGPUSampler(
		device,
		{
			min_filter = .LINEAR,
			mag_filter = .LINEAR,
			mipmap_mode = .LINEAR,
			max_lod = 1000,
			address_mode_u = .CLAMP_TO_EDGE,
			address_mode_v = .CLAMP_TO_EDGE,
			address_mode_w = .CLAMP_TO_EDGE,
		},
	)

	identity := [4]f32{1, 0, 0, 1}
	no_clip := [4]f32{-1e9, -1e9, 2e9, 2e9}
	base := Instance {
		clip       = no_clip,
		params     = {1, 0, 0, 1},
		xform      = identity,
		clip_xform = identity,
		outer      = no_clip,
	}
	instances: [6]Instance
	for &i in instances do i = base
	// The first is skipped: the draw starts at instance 1, as dui's batches do.
	instances[1].rect = {4, 4, 48, 48}
	instances[1].radii = 6
	instances[1].color0 = {255, 0, 0, 255}
	instances[1].meta = {0, 1, 0, 0}
	instances[2].rect = {32, 32, 40, 24}
	instances[2].color0 = {0, 255, 0, 128}
	instances[2].meta = {0, 1, 0, 0}
	instances[3].rect = {88, 8, 32, 32}
	instances[3].uv = {0, 0, 1, 1}
	instances[3].meta = {0, 3, 3, 0}
	instances[4].rect = {4, 64, 24, 24}
	instances[4].uv = {0, 0, 24, 0}
	instances[4].meta = {0, 2, 0, 0}
	instances[5].rect = {88, 64, 24, 24}
	instances[5].meta = {0, 4, 0, 0}

	f :: proc(v: f32) -> u32 {return transmute(u32)v}
	// A solid paint record at word 0: header, box, offset, tile, then the RGBA8 color.
	bands := [8]u32{0, f(1), f(1), 0, 0, 0, 0, 0xFF0080FF}
	// Garbage, so that reading curves where bands belong shows.
	curves := [8]u32{0x7f7f7f7f, 0x7f7f7f7f, 0x7f7f7f7f, 0x7f7f7f7f, 1, 2, 3, 4}

	vertex := buffer(device, {.VERTEX}, instances[:])
	bands_buffer := buffer(device, {.GRAPHICS_STORAGE_READ}, bands[:])
	curves_buffer := buffer(device, {.GRAPHICS_STORAGE_READ}, curves[:])
	upload(device, ramp, 1, 1, {0, 255, 255, 255})
	upload(device, empty, 1, 1, {0, 0, 0, 0})
	upload(
		device,
		picture,
		2,
		2,
		{0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 0, 255, 255, 0, 255, 255},
	)

	cmd := sdl.AcquireGPUCommandBuffer(device)
	color := sdl.GPUColorTargetInfo {
		texture     = target,
		clear_color = {0, 0, 0, 1},
		load_op     = .CLEAR,
		store_op    = .STORE,
	}
	pass := sdl.BeginGPURenderPass(cmd, &color, 1, nil)
	sdl.BindGPUGraphicsPipeline(pass, pipeline)
	view := [8]f32{W, H, 0, 0, 1, 0, 0, 0}
	sdl.PushGPUVertexUniformData(cmd, 0, &view, size_of(view))
	sizes := [4]u32{}
	sdl.PushGPUFragmentUniformData(cmd, 0, &sizes, size_of(sizes))
	sdl.SetGPUViewport(pass, {0, 0, W, H, 0, 1})
	storage := [2]^sdl.GPUBuffer{curves_buffer, bands_buffer}
	sdl.BindGPUFragmentStorageBuffers(pass, 0, &storage[0], 2)
	binding := sdl.GPUBufferBinding{vertex, 0}
	sdl.BindGPUVertexBuffers(pass, 0, &binding, 1)
	samplers: [SLOTS + 1]sdl.GPUTextureSamplerBinding
	samplers[0] = {ramp, sampler}
	for s in 1 ..= SLOTS do samplers[s] = {empty, sampler}
	samplers[1 + 3] = {picture, sampler}
	sdl.BindGPUFragmentSamplers(pass, 0, &samplers[0], len(samplers))
	sdl.DrawGPUPrimitives(pass, 4, len(instances) - 1, 0, 1)
	sdl.EndGPURenderPass(pass)

	readback := sdl.CreateGPUTransferBuffer(device, {usage = .DOWNLOAD, size = W * H * 4})
	copy_pass := sdl.BeginGPUCopyPass(cmd)
	sdl.DownloadFromGPUTexture(
		copy_pass,
		{texture = target, w = W, h = H, d = 1},
		{transfer_buffer = readback},
	)
	sdl.EndGPUCopyPass(copy_pass)
	fence := sdl.SubmitGPUCommandBufferAndAcquireFence(cmd)
	if fence == nil || !sdl.WaitForGPUFences(device, true, &fence, 1) do fail("submit")

	pixels := ([^]u8)(sdl.MapGPUTransferBuffer(device, readback, false))[:W * H * 4]
	out := len(os.args) > 1 ? os.args[1] : "build/d3d12.png"
	img := image.Image {
		width    = W,
		height   = H,
		channels = 4,
		depth    = 8,
	}
	append(&img.pixels, ..pixels)
	if err := png.save(out, &img); err != nil do fmt.eprintln("writing", out, "failed:", err)

	failed := 0
	for c in CHECKS {
		at := (c.y * W + c.x) * 4
		got := [4]u8{pixels[at], pixels[at + 1], pixels[at + 2], pixels[at + 3]}
		ok := true
		for k in 0 ..< 4 do if abs(int(got[k]) - int(c.want[k])) > 1 do ok = false
		fmt.printfln(
			"%s %s at %d,%d: %v (want %v)",
			ok ? "ok  " : "FAIL",
			c.name,
			c.x,
			c.y,
			got,
			c.want,
		)
		if !ok do failed += 1
	}
	if failed > 0 {
		fmt.printfln("%d of %d checks failed; see %s", failed, len(CHECKS), out)
		os.exit(1)
	}
	fmt.printfln("all %d checks pass; image in %s", len(CHECKS), out)
}

fail :: proc(what: string) -> ! {
	fmt.eprintln(what, "failed:", sdl.GetError())
	os.exit(1)
}

shader :: proc(
	device: ^sdl.GPUDevice,
	code: string,
	stage: sdl.GPUShaderStage,
	samplers, uniforms, storage: u32,
) -> ^sdl.GPUShader {
	s := sdl.CreateGPUShader(
		device,
		{
			code_size = len(code),
			code = raw_data(code),
			entrypoint = stage == .VERTEX ? "vs" : "fs",
			format = {.DXIL},
			stage = stage,
			num_samplers = samplers,
			num_uniform_buffers = uniforms,
			num_storage_buffers = storage,
		},
	)
	if s == nil do fail("SDL_CreateGPUShader")
	return s
}

create_pipeline :: proc(
	device: ^sdl.GPUDevice,
	vs, fs: ^sdl.GPUShader,
) -> ^sdl.GPUGraphicsPipeline {
	vertex_buffer := sdl.GPUVertexBufferDescription {
		slot       = 0,
		pitch      = size_of(Instance),
		input_rate = .INSTANCE,
	}
	blend := sdl.GPUColorTargetDescription {
		format = .R8G8B8A8_UNORM,
		blend_state = {
			src_color_blendfactor = .ONE,
			dst_color_blendfactor = .ONE_MINUS_SRC_ALPHA,
			color_blend_op = .ADD,
			src_alpha_blendfactor = .ONE,
			dst_alpha_blendfactor = .ONE_MINUS_SRC_ALPHA,
			alpha_blend_op = .ADD,
			enable_blend = true,
		},
	}
	p := sdl.CreateGPUGraphicsPipeline(
		device,
		{
			vertex_shader = vs,
			fragment_shader = fs,
			vertex_input_state = {
				vertex_buffer_descriptions = &vertex_buffer,
				num_vertex_buffers = 1,
				vertex_attributes = &ATTRIBS[0],
				num_vertex_attributes = len(ATTRIBS),
			},
			primitive_type = .TRIANGLESTRIP,
			target_info = {color_target_descriptions = &blend, num_color_targets = 1},
		},
	)
	if p == nil do fail("SDL_CreateGPUGraphicsPipeline")
	return p
}

texture :: proc(
	device: ^sdl.GPUDevice,
	w, h: u32,
	usage: sdl.GPUTextureUsageFlags,
) -> ^sdl.GPUTexture {
	t := sdl.CreateGPUTexture(
		device,
		{
			type = .D2,
			format = .R8G8B8A8_UNORM,
			usage = usage,
			width = w,
			height = h,
			layer_count_or_depth = 1,
			num_levels = 1,
		},
	)
	if t == nil do fail("SDL_CreateGPUTexture")
	return t
}

staged :: proc(device: ^sdl.GPUDevice, data: []byte) -> ^sdl.GPUTransferBuffer {
	transfer := sdl.CreateGPUTransferBuffer(device, {usage = .UPLOAD, size = u32(len(data))})
	mapped := ([^]u8)(sdl.MapGPUTransferBuffer(device, transfer, false))
	copy_slice(mapped[:len(data)], data)
	sdl.UnmapGPUTransferBuffer(device, transfer)
	return transfer
}

buffer :: proc(
	device: ^sdl.GPUDevice,
	usage: sdl.GPUBufferUsageFlags,
	data: []$T,
) -> ^sdl.GPUBuffer {
	bytes := ([^]u8)(raw_data(data))[:len(data) * size_of(T)]
	b := sdl.CreateGPUBuffer(device, {usage = usage, size = u32(len(bytes))})
	transfer := staged(device, bytes)
	cmd := sdl.AcquireGPUCommandBuffer(device)
	copy_pass := sdl.BeginGPUCopyPass(cmd)
	sdl.UploadToGPUBuffer(
		copy_pass,
		{transfer_buffer = transfer},
		{buffer = b, size = u32(len(bytes))},
		false,
	)
	sdl.EndGPUCopyPass(copy_pass)
	_ = sdl.SubmitGPUCommandBuffer(cmd)
	sdl.ReleaseGPUTransferBuffer(device, transfer)
	return b
}

upload :: proc(device: ^sdl.GPUDevice, t: ^sdl.GPUTexture, w, h: u32, data: []u8) {
	transfer := staged(device, data)
	cmd := sdl.AcquireGPUCommandBuffer(device)
	copy_pass := sdl.BeginGPUCopyPass(cmd)
	sdl.UploadToGPUTexture(
		copy_pass,
		{transfer_buffer = transfer},
		{texture = t, w = w, h = h, d = 1},
		false,
	)
	sdl.EndGPUCopyPass(copy_pass)
	_ = sdl.SubmitGPUCommandBuffer(cmd)
	sdl.ReleaseGPUTransferBuffer(device, transfer)
}
