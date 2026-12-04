// The renderer's public API on a real GPU device. SDL video wants the main thread, which odin
// test does not give, so this runs as a program: mise run test.
package gpu_test

import dui "../../dui"
import sdl "../../dui/libs/sdl3"
import dt "../../dui/testing"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:sync"
import "core:time"

INTER :: cstring("examples/gallery/assets/Inter-Regular.ttf")

failures := 0

expect :: proc(ok: bool, what: string, loc := #caller_location) {
	if ok do return

	fmt.eprintfln("FAIL %v: %s", loc, what)
	failures += 1
}

pixel :: proc(pixels: []u8, w, x, y: int) -> [4]u8 {
	at := (y * w + x) * 4
	return {pixels[at], pixels[at + 1], pixels[at + 2], pixels[at + 3]}
}

draw_into_target :: proc(renderer: ^dui.Renderer) {
	target := dui.target_create(renderer, 64, 64)
	expect(target != 0, "target")
	expect(dui.texture_size(renderer, target) == {64, 64}, "target size")

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	dui.record_begin(renderer, &batch)
	dui.push_rect(renderer, {8, 8, 16, 16}, {255, 0, 0, 255})
	expect(dui.opacity_layer_begin(renderer, {32, 32, 16, 16}), "layer")
	dui.push_rect(renderer, {32, 32, 16, 16}, {0, 0, 255, 255})
	dui.opacity_layer_end(renderer, 0.5)
	dui.record_end(renderer, &batch)
	expect(len(batch.instances) == 3, "recorded instances")

	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})
	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	expect(pixel(pixels, w, 16, 16) == {255, 0, 0, 255}, "red square")
	expect(pixel(pixels, w, 2, 2) == {255, 255, 255, 255}, "clear color")
	half := pixel(pixels, w, 40, 40)
	expect(half.b == 255 && half.r > 100 && half.r < 160, fmt.tprint("layer at half opacity", half))

	// A kept buffer drawn with a camera: the square twice the size, moved right.
	buffer: dui.Gpu_Buffer
	defer dui.buffer_destroy(renderer, &buffer)
	dui.batch_begin(&batch)
	dui.record_begin(renderer, &batch)
	dui.push_rect(renderer, {0, 0, 8, 8}, {0, 255, 0, 255})
	dui.record_end(renderer, &batch)
	dui.buffer_upload(renderer, &buffer, &batch)
	expect(dui.buffer_valid(renderer, &buffer), "buffer valid")

	expect(dui.pass_begin(renderer, target, clear = dui.Color{0, 0, 0, 255}), "pass")
	dui.draw_buffer(renderer, &buffer, {scale = 2, offset = {40, 0}})
	dui.pass_end(renderer)
	pixels, w, _, ok = dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	expect(pixel(pixels, w, 50, 8) == {0, 255, 0, 255}, fmt.tprint("buffer with camera", pixel(pixels, w, 50, 8)))
	expect(pixel(pixels, w, 30, 8) == {0, 0, 0, 255}, "outside the buffer")

	dui.texture_destroy(renderer, target)
}

glyphs_draw :: proc(renderer: ^dui.Renderer) {
	font := dui.font_load(renderer, INTER)
	target := dui.target_create(renderer, 64, 32)
	defer dui.texture_destroy(renderer, target)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	glyphs := dui.shaped_glyphs(renderer, dui.shape_plain(renderer, font, "H"))
	dui.record_begin(renderer, &batch)
	end := dui.push_glyphs(renderer, glyphs, {4, 24}, 24, {0, 0, 0, 255})
	dui.record_end(renderer, &batch)
	expect(end.x > 15, "pen advanced")

	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})
	pixels, w, h, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	dark := 0
	for y in 0 ..< h {
		for x in 0 ..< w {
			if pixel(pixels, w, x, y).r < 100 do dark += 1
		}
	}
	expect(dark > 20, fmt.tprint("glyph ink", dark))
}

// A draw_host callback's pass on the UI's target lands between what the UI pushed before and after.
pass_keeps_order :: proc(renderer: ^dui.Renderer) {
	target := dui.target_create(renderer, 32, 32)
	defer dui.texture_destroy(renderer, target)
	renderer.main = {
		texture = target,
	}
	defer renderer.main = {}

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)
	buffer: dui.Gpu_Buffer
	defer dui.buffer_destroy(renderer, &buffer)
	dui.record_begin(renderer, &batch)
	dui.push_rect(renderer, {0, 0, 16, 16}, {0, 255, 0, 255})
	dui.record_end(renderer, &batch)
	dui.buffer_upload(renderer, &buffer, &batch)

	dui.push_rect(renderer, {0, 0, 32, 32}, {255, 0, 0, 255})
	expect(dui.pass_begin(renderer), "pass on the UI target")
	dui.draw_buffer(renderer, &buffer)
	dui.pass_end(renderer)
	dui.push_rect(renderer, {8, 8, 16, 16}, {0, 0, 255, 255})
	expect(dui.pass_begin(renderer), "pass")
	dui.pass_end(renderer)

	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	expect(pixel(pixels, w, 28, 28) == {255, 0, 0, 255}, "pushed before")
	expect(pixel(pixels, w, 4, 4) == {0, 255, 0, 255}, "buffer over it")
	expect(pixel(pixels, w, 12, 12) == {0, 0, 255, 255}, "pushed after on top")
}

// Yellow where x < 36 and y < 10 in the region's texture, transparent elsewhere. The SPIR-V
// comes from region.vert and region.frag (scripts/spirv.nu).
when ODIN_OS == .Darwin {
	REGION_VERTEX :: `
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
	REGION_FRAGMENT :: REGION_VERTEX
	REGION_ENTRIES :: [2]cstring{"vs", "fs"}
	REGION_FORMAT :: sdl.GPUShaderFormat{.MSL}
} else {
	REGION_VERTEX :: #load("region.vert.spv", string)
	REGION_FRAGMENT :: #load("region.frag.spv", string)
	REGION_ENTRIES :: [2]cstring{"main", "main"}
	REGION_FORMAT :: sdl.GPUShaderFormat{.SPIRV}
}

Region_App :: struct {
	pipeline:   ^sdl.GPUGraphicsPipeline,
	device:     ^sdl.GPUDevice,
	generation: u32,
	pipelines:  int,
	width:      f32,
	draws:      int,
	prepares:   int,
	rect_px:    dui.Rect,
	size:       [2]u32,
	// Draw with gpu_box instead of a region.
	box:        bool,
	box_id:     dui.Id,
	host:       dui.Draw_Target,
	hosts:      int,
}

region_pipeline :: proc(device: ^sdl.GPUDevice, format: sdl.GPUTextureFormat) -> ^sdl.GPUGraphicsPipeline {
	shader :: proc(device: ^sdl.GPUDevice, code: string, entry: cstring, stage: sdl.GPUShaderStage) -> ^sdl.GPUShader {
		return sdl.CreateGPUShader(
			device,
			{code_size = len(code), code = raw_data(code), entrypoint = entry, format = REGION_FORMAT, stage = stage},
		)
	}
	vertex := shader(device, REGION_VERTEX, REGION_ENTRIES[0], .VERTEX)
	fragment := shader(device, REGION_FRAGMENT, REGION_ENTRIES[1], .FRAGMENT)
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

region_prepare :: proc(gpu: ^dui.Gpu_Region, app: ^Region_App) -> bool {
	app.prepares += 1
	app.rect_px = gpu.rect_px
	app.size = gpu.size
	if app.generation != gpu.generation {
		if app.pipeline != nil && app.device == gpu.device do sdl.ReleaseGPUGraphicsPipeline(app.device, app.pipeline)
		app.generation = gpu.generation
		app.device = gpu.device
		app.pipeline = region_pipeline(gpu.device, gpu.format)
		app.pipelines += 1
	}
	if !gpu.fresh || app.pipeline == nil do return false

	app.draws += 1
	target := sdl.GPUColorTargetInfo {
		texture  = gpu.texture,
		load_op  = .CLEAR,
		store_op = .STORE,
	}
	pass := sdl.BeginGPURenderPass(gpu.command_buffer, &target, 1, nil)
	sdl.BindGPUGraphicsPipeline(pass, app.pipeline)
	sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0)
	sdl.EndGPURenderPass(pass)
	return false
}

region_draw :: proc(ui: ^dui.UI, rect: dui.Rect, app: ^Region_App) {
	dui.region_gpu(ui, region_prepare, app)
	dui.draw_host(ui, rect, app)
	dui.draw_rect(ui, {rect.x, rect.y, 5, 5}, {0, 0, 255, 255})
}

region_host :: proc(renderer: ^dui.Renderer, rect_px: dui.Rect, density: f32, user: rawptr) {
	app := (^Region_App)(user)
	app.host = dui.draw_target(renderer)
	app.hosts += 1
}

region_app :: proc(ui: ^dui.UI, data: rawptr) {
	app := (^Region_App)(data)
	clip_box := dui.Box {
		width = dui.fixed(40),
		height = dui.fixed(64),
		padding = {left = 10, top = 10},
		fill = {255, 0, 0, 255},
		clip = true,
	}
	if dui.box(ui, clip_box) {
		region_box := dui.Box {
			width  = dui.fixed(app.width),
			height = dui.fixed(20),
		}
		if app.box {
			dui.gpu_box(ui, region_box, region_prepare, app)
			app.box_id = ui.last_id
			dui.leaf(
				ui,
				{
					position = .Absolute,
					offset = {10, 10},
					width = dui.fixed(5),
					height = dui.fixed(5),
					fill = {0, 0, 255, 255},
				},
			)
		} else {
			dui.region(ui, region_box, region_draw, app)
		}
	}
}

// A region drawn by the app's own pipeline: in paint order, clipped by its parent, and kept.
gpu_region_order :: proc(renderer: ^dui.Renderer) {
	app := Region_App {
		width = 40,
	}
	defer if app.pipeline != nil do sdl.ReleaseGPUGraphicsPipeline(app.device, app.pipeline)

	harness: dt.Harness
	dt.start(&harness, region_app, &app, {64, 64})
	defer dt.stop(&harness)

	white := dui.Color{255, 255, 255, 255}
	check :: proc(renderer: ^dui.Renderer, target: dui.Texture, what: string) {
		pixels, w, _, ok := dui.texture_read(renderer, target)
		expect(ok, "read")
		if !ok do return

		expect(
			pixel(pixels, w, 20, 15) == {255, 255, 0, 255},
			fmt.tprint(what, "region pixels", pixel(pixels, w, 20, 15)),
		)
		expect(
			pixel(pixels, w, 12, 12) == {0, 0, 255, 255},
			fmt.tprint(what, "UI after on top", pixel(pixels, w, 12, 12)),
		)
		expect(
			pixel(pixels, w, 20, 25) == {255, 0, 0, 255},
			fmt.tprint(what, "UI before below", pixel(pixels, w, 20, 25)),
		)
		expect(pixel(pixels, w, 45, 15) == {255, 255, 255, 255}, fmt.tprint(what, "clipped", pixel(pixels, w, 45, 15)))
	}

	target := dui.offscreen_render(renderer, harness.out.commands, 64, 64, white)
	expect(target != 0, "offscreen render")
	expect(app.rect_px == {10, 10, 40, 20}, fmt.tprint("region rect", app.rect_px))
	expect(app.size == {40, 20}, "region texture size")
	check(renderer, target, "first")

	// Same size: the texture keeps what was drawn, so the app may skip drawing.
	target = dui.offscreen_render(renderer, harness.out.commands, 64, 64, white)
	expect(app.prepares == 2 && app.draws == 1, fmt.tprint("kept", app.prepares, app.draws))
	check(renderer, target, "kept")

	app.width = 36
	dt.frame(&harness)
	_ = dui.offscreen_render(renderer, harness.out.commands, 64, 64, white)
	expect(app.draws == 2 && app.size == {36, 20}, "resized texture is fresh")
	expect(app.hosts == 0, "no draw_host callback set")

	// The draw_host callback the region asks for gets the frame's GPU context.
	renderer.draw_host = region_host
	defer renderer.draw_host = nil
	_ = dui.offscreen_render(renderer, harness.out.commands, 64, 64, white)
	expect(app.hosts == 1, "draw_host called once")
	expect(app.host.command_buffer != nil && app.host.gpu_texture != nil, "draw_host GPU context")
	expect(app.host.device == renderer.device && app.host.generation == renderer.generation, "draw_host device")

	// A recreated device: prepare sees a new generation and a fresh texture.
	renderer.generation += 1
	_ = dui.offscreen_render(renderer, harness.out.commands, 64, 64, white)
	expect(app.pipelines == 2, fmt.tprint("pipeline rebuilt on a new generation", app.pipelines))
}

// gpu_box draws like a region in paint order but takes no pointer input.
gpu_box_draws_without_input :: proc(renderer: ^dui.Renderer) {
	app := Region_App {
		width = 40,
		box   = true,
	}
	defer if app.pipeline != nil do sdl.ReleaseGPUGraphicsPipeline(app.device, app.pipeline)

	harness: dt.Harness
	dt.start(&harness, region_app, &app, {64, 64})
	defer dt.stop(&harness)

	for node in harness.ui.nodes {
		if node.id == app.box_id do expect(.Hit not_in node.flags, "gpu_box takes no input")
	}

	target := dui.offscreen_render(renderer, harness.out.commands, 64, 64, {255, 255, 255, 255})
	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	expect(pixel(pixels, w, 20, 15) == {255, 255, 0, 255}, fmt.tprint("gpu_box pixels", pixel(pixels, w, 20, 15)))
	expect(pixel(pixels, w, 12, 12) == {0, 0, 255, 255}, fmt.tprint("UI after on top", pixel(pixels, w, 12, 12)))
	expect(pixel(pixels, w, 20, 25) == {255, 0, 0, 255}, fmt.tprint("UI before below", pixel(pixels, w, 20, 25)))
}

Read_Later :: struct {
	calls: int,
	color: [4]u8,
	size:  [2]int,
}

// texture_read_later hands the pixels over once the GPU is through, without a wait in between.
read_later :: proc(renderer: ^dui.Renderer) {
	target := dui.target_create(renderer, 16, 8)
	defer dui.texture_destroy(renderer, target)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)
	dui.record_begin(renderer, &batch)
	dui.record_end(renderer, &batch)
	dui.draw_batch(renderer, &batch, target, clear = dui.Color{0, 128, 255, 255})

	got: Read_Later
	done :: proc(pixels: []u8, w, h: int, user: rawptr) {
		got := (^Read_Later)(user)
		got.calls += 1
		got.size = {w, h}
		if pixels != nil do got.color = pixel(pixels, w, 3, 3)
	}
	expect(dui.texture_read_later(renderer, target, done, rawptr(&got)), "read later")
	expect(got.calls == 0, "not delivered at once")
	dui.texture_read_poll(renderer, wait = true)
	expect(got.calls == 1, "delivered")
	expect(got.size == {16, 8}, fmt.tprint("read size", got.size))
	expect(got.color == {0, 128, 255, 255}, fmt.tprint("read pixels", got.color))
}

image_reader: int

image_source :: proc(src: string, allocator: runtime.Allocator) -> ([]u8, bool) {
	sync.atomic_store(&image_reader, sync.current_thread_id())
	data, err := os.read_entire_file(src, allocator)
	return data, err == nil
}

// The renderer's images go through the shared Image_Cache; sources are read on a decode thread.
renderer_images :: proc(renderer: ^dui.Renderer) {
	renderer.image_source = image_source
	defer renderer.image_source = nil
	target := dui.target_create(renderer, 32, 32)
	defer dui.texture_destroy(renderer, target)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	drawn := false
	for _ in 0 ..< 2000 {
		dui.batch_begin(&batch)
		dui.record_begin(renderer, &batch)
		info := dui.push_image(renderer, "examples/gallery/assets/portrait.png", {0, 0, 32, 32})
		dui.record_end(renderer, &batch)
		if info.state == .Ready && len(batch.instances) > 0 {
			expect(info.size == {600, 900}, fmt.tprint("image size", info.size))
			drawn = true
			break
		}
		dui.image_cache_poll(&renderer.images)
		time.sleep(time.Millisecond)
	}
	expect(drawn, "image drawn once decoded")
	expect(image_reader != 0 && image_reader != sync.current_thread_id(), "source read on a decode thread")
	if !drawn do return

	white := dui.Color{255, 255, 255, 255}
	dui.draw_batch(renderer, &batch, target, clear = white)
	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if ok do expect(pixel(pixels, w, 16, 16) != {255, 255, 255, 255}, "image pixels")
}

main :: proc() {
	if !sdl.Init({.VIDEO}) {
		fmt.eprintln("gpu test skipped:", sdl.GetError())
		return
	}
	defer sdl.Quit()

	renderer: dui.Renderer
	if !dui.offscreen_init(&renderer) {
		fmt.eprintln("gpu test skipped: no GPU device")
		dui.offscreen_destroy(&renderer)
		return
	}

	draw_into_target(&renderer)
	glyphs_draw(&renderer)
	pass_keeps_order(&renderer)
	gpu_region_order(&renderer)
	gpu_box_draws_without_input(&renderer)
	read_later(&renderer)
	renderer_images(&renderer)
	dui.offscreen_destroy(&renderer)

	if failures > 0 do os.exit(1)
	fmt.println("gpu api: all checks passed")
}
