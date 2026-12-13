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
	expect(
		half.b == 255 && half.r > 100 && half.r < 160,
		fmt.tprint("layer at half opacity", half),
	)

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

	expect(
		pixel(pixels, w, 50, 8) == {0, 255, 0, 255},
		fmt.tprint("buffer with camera", pixel(pixels, w, 50, 8)),
	)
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

// A busy frame can borrow a smaller glyph or have no bitmap at all. Both must
// be rasterised at the requested size when the same label is drawn again.
glyphs_retry_after_budget :: proc(renderer: ^dui.Renderer) {
	font := dui.font_load(renderer, INTER)
	commands := [1]dui.Command {
		{
			kind = .Text,
			text = "W",
			font = font,
			size = 14,
			color = {0, 0, 0, 255},
			rect = {2, 0, 90, 48},
		},
	}
	white := dui.Color{255, 255, 255, 255}
	dui.offscreen_render(renderer, commands[:], 96, 48, white)
	dui.offscreen_submit(renderer)

	commands[0].text = "WG"
	commands[0].size = 32
	dui.sched_begin(&renderer.sched, true)
	renderer.sched.reserve = renderer.sched.period
	dui.offscreen_render(renderer, commands[:], 96, 48, white)
	expect(dui.sched_end(&renderer.sched), "glyph rasterisation deferred")
	dui.offscreen_submit(renderer)

	target := dui.offscreen_render(renderer, commands[:], 96, 48, white)
	pixels, w, h, ok := dui.texture_read(renderer, target)
	expect(ok, "read retried label")
	if !ok do return

	ink: [2]int
	for y in 0 ..< h {
		for x in 0 ..< w {
			if pixel(pixels, w, x, y).r < 128 do ink[int(x >= 33)] += 1
		}
	}
	expect(ink[0] > 100, fmt.tprint("W replaced its smaller fallback", ink[0]))
	expect(ink[1] > 80, fmt.tprint("G appeared after a deferred raster", ink[1]))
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

Region_App :: struct {
	pipeline:   Region_Pipeline,
	device:     dui.Native_Device,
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

region_prepare :: proc(gpu: ^dui.Gpu_Region, app: ^Region_App) -> bool {
	app.prepares += 1
	app.rect_px = gpu.rect_px
	app.size = gpu.size
	if app.generation != gpu.generation {
		if app.pipeline != nil && app.device == gpu.device do region_pipeline_free(app.device, app.pipeline)
		app.generation = gpu.generation
		app.device = gpu.device
		app.pipeline = region_pipeline(gpu.device, gpu.format)
		app.pipelines += 1
	}
	if !gpu.fresh || app.pipeline == nil do return false

	app.draws += 1
	region_record(gpu, app.pipeline)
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
	defer if app.pipeline != nil do region_pipeline_free(app.device, app.pipeline)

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
		expect(
			pixel(pixels, w, 45, 15) == {255, 255, 255, 255},
			fmt.tprint(what, "clipped", pixel(pixels, w, 45, 15)),
		)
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
	expect(
		app.host.device == renderer.device && app.host.generation == renderer.generation,
		"draw_host device",
	)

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
	defer if app.pipeline != nil do region_pipeline_free(app.device, app.pipeline)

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

	expect(
		pixel(pixels, w, 20, 15) == {255, 255, 0, 255},
		fmt.tprint("gpu_box pixels", pixel(pixels, w, 20, 15)),
	)
	expect(
		pixel(pixels, w, 12, 12) == {0, 0, 255, 255},
		fmt.tprint("UI after on top", pixel(pixels, w, 12, 12)),
	)
	expect(
		pixel(pixels, w, 20, 25) == {255, 0, 0, 255},
		fmt.tprint("UI before below", pixel(pixels, w, 20, 25)),
	)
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
	dui.push_rect(renderer, {10, 2, 4, 4}, {255, 0, 0, 255})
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

	// Part of the texture: the red square alone.
	part: Read_Later
	expect(
		dui.texture_read_later(renderer, target, done, rawptr(&part), {10, 2, 4, 4}),
		"read part",
	)
	dui.texture_read_poll(renderer, wait = true)
	expect(part.size == {4, 4}, fmt.tprint("part size", part.size))
	expect(part.color == {255, 0, 0, 255}, fmt.tprint("part pixels", part.color))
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
	expect(
		image_reader != 0 && image_reader != sync.current_thread_id(),
		"source read on a decode thread",
	)
	if !drawn do return

	white := dui.Color{255, 255, 255, 255}
	dui.draw_batch(renderer, &batch, target, clear = white)
	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if ok do expect(pixel(pixels, w, 16, 16) != {255, 255, 255, 255}, "image pixels")
}

// Small opacity groups size their offscreen target to the subtree instead of the whole window,
// and still composite accurately at offset, nested, and clipped.
opacity_group_bounds :: proc(renderer: ^dui.Renderer) {
	Group_App :: struct {}
	app: Group_App
	build :: proc(ui: ^dui.UI, data: rawptr) {
		// Small 24x24 button at (300, 200) with opacity 0.5 on a 512x512 white canvas.
		if dui.box(
			ui,
			{
				position = .Absolute,
				offset   = {300, 200},
				width    = dui.fixed(24),
				height   = dui.fixed(24),
				fill     = {255, 0, 0, 255},
				opacity  = 0.5,
			},
		) {}
		// Nested opacity 0.5 inside 0.5 at (60, 60): red over white -> ~25% red.
		if dui.box(
			ui,
			{
				position = .Absolute,
				offset   = {60, 60},
				width    = dui.fixed(40),
				height   = dui.fixed(40),
				opacity  = 0.5,
			},
		) {
			dui.leaf(
				ui,
				{
					position = .Absolute,
					offset   = {8, 8},
					width    = dui.fixed(24),
					height   = dui.fixed(24),
					fill     = {0, 0, 255, 255},
					opacity  = 0.5,
				},
			)
		}
		// Clipped opacity group at (160, 60): only left half visible inside 20x40 clip box.
		if dui.box(
			ui,
			{
				position = .Absolute,
				offset   = {160, 60},
				width    = dui.fixed(20),
				height   = dui.fixed(40),
				clip     = true,
			},
		) {
			dui.leaf(
				ui,
				{
					width   = dui.fixed(40),
					height  = dui.fixed(40),
					fill    = {0, 255, 0, 255},
					opacity = 0.5,
				},
			)
		}
	}

	harness: dt.Harness
	dt.start(&harness, build, &app, {512, 512})
	defer dt.stop(&harness)

	target := dui.offscreen_render(renderer, harness.out.commands, 512, 512, {255, 255, 255, 255})
	expect(target != 0, "opacity group offscreen render")
	expect(len(renderer.group_textures) >= 2, "nested group textures allocated")
	if len(renderer.group_textures) >= 1 {
		sz := dui.texture_size(renderer, renderer.group_textures[0])
		expect(
			sz.x > 0 && sz.x <= 128 && sz.y > 0 && sz.y <= 128,
			fmt.tprint("tight group texture size", sz),
		)
	}

	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "opacity group read")
	if !ok do return

	// 50% red over white -> (255, ~128, ~128, 255)
	p1 := pixel(pixels, w, 312, 212)
	expect(
		p1[0] == 255 && p1[1] >= 125 && p1[1] <= 131 && p1[2] >= 125 && p1[2] <= 131,
		fmt.tprint("single group pixel", p1),
	)
	expect(pixel(pixels, w, 290, 212) == {255, 255, 255, 255}, "outside single group stays white")

	// 25% blue over white -> (~191, ~191, 255, 255)
	p2 := pixel(pixels, w, 80, 80)
	expect(
		p2[2] == 255 && p2[0] >= 188 && p2[0] <= 195 && p2[1] >= 188 && p2[1] <= 195,
		fmt.tprint("nested group pixel", p2),
	)

	// Clipped 50% green over white: inside clip (170, 80) blended, outside clip (190, 80) white.
	p3 := pixel(pixels, w, 170, 80)
	expect(
		p3[1] == 255 && p3[0] >= 125 && p3[0] <= 131 && p3[2] >= 125 && p3[2] <= 131,
		fmt.tprint("clipped group inside", p3),
	)
	expect(pixel(pixels, w, 190, 80) == {255, 255, 255, 255}, "clipped group outside stays white")

	// On unified-memory Metal, shared glyph atlas pages keep no permanent CPU shadow copy.
	when ODIN_OS == .Darwin {
		if renderer.unified_memory && len(renderer.atlas.pages) > 0 {
			expect(len(renderer.atlas.pages[0].data) == 0, "unified-memory atlas has no CPU shadow")
		}
	}
}

// Occluded, minimized, and hidden windows pause GPU painting and repaint on expose/restore/show,
// while unfocused-but-visible windows and intentionally offscreen hidden windows keep painting.
window_visibility_pauses_paint :: proc() {
	sdl_win := sdl.CreateWindow("dui vis test", 160, 120, {.HIDDEN})
	if sdl_win == nil do return
	defer sdl.DestroyWindow(sdl_win)

	ui: dui.UI
	dui.ui_init(&ui, {})
	defer dui.ui_destroy(&ui)

	win: dui.Window
	win.fixed_prefs = true
	dui.window_attach(&win, sdl_win, &ui)
	defer dui.window_detach(&win)
	if !dui.window_gpu_open(&win) do return

	frame_num := 0
	build_frame :: proc(ui: ^dui.UI, n: int) -> ^dui.Output {
		dui.frame_begin(ui, {160, 120}, f64(n) * 0.1)
		c := u8((n * 37) % 255)
		dui.leaf(ui, {width = dui.fixed(40), height = dui.fixed(40), fill = {c, 80, 160, 255}})
		return dui.frame_end(ui)
	}

	// Intentionally hidden offscreen window keeps painting.
	expect(win.offscreen, "hidden window starts offscreen")
	expect(ui.window_visible, "offscreen window reports visible")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "offscreen first paint")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "offscreen subsequent paint")

	// Simulate an on-screen window (detach SDL .HIDDEN flag from visibility query while keeping
	// the hidden test window off the desktop).
	saved_win := win.window
	win.window = nil
	defer win.window = saved_win
	win.offscreen = false
	win.hidden = false
	win.occluded = false
	win.minimized = false

	// Unfocused but visible window keeps painting.
	ev := sdl.Event{type = .WINDOW_FOCUS_LOST}
	_ = dui.window_event(&win, &ev)
	expect(!ui.window_focused && ui.window_visible, "unfocused window stays visible")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "unfocused window still paints")

	// Occluded window skips painting and marks dirty; expose repaints immediately.
	ev = sdl.Event{type = .WINDOW_OCCLUDED}
	_ = dui.window_event(&win, &ev)
	expect(!ui.window_visible, "occluded window is not visible")
	frame_num += 1
	expect(!dui.window_paint(&win, build_frame(&ui, frame_num)), "occluded window skips paint")
	expect(!win.painted, "skipped occluded change leaves window needing repaint")
	ev = sdl.Event{type = .WINDOW_EXPOSED}
	expect(.Repaint in dui.window_event(&win, &ev), "expose asks for repaint")
	expect(ui.window_visible, "exposed window is visible again")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "exposed window repaints")

	// Minimized window skips painting; restore repaints immediately.
	ev = sdl.Event{type = .WINDOW_MINIMIZED}
	_ = dui.window_event(&win, &ev)
	expect(!ui.window_visible, "minimized window is not visible")
	frame_num += 1
	expect(!dui.window_paint(&win, build_frame(&ui, frame_num)), "minimized window skips paint")
	ev = sdl.Event{type = .WINDOW_RESTORED}
	expect(.Repaint in dui.window_event(&win, &ev), "restore asks for repaint")
	expect(ui.window_visible, "restored window is visible again")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "restored window repaints")

	// Hidden window skips painting; show repaints immediately.
	ev = sdl.Event{type = .WINDOW_HIDDEN}
	_ = dui.window_event(&win, &ev)
	expect(!ui.window_visible, "hidden window is not visible")
	frame_num += 1
	expect(!dui.window_paint(&win, build_frame(&ui, frame_num)), "hidden window skips paint")
	ev = sdl.Event{type = .WINDOW_SHOWN}
	expect(.Repaint in dui.window_event(&win, &ev), "show asks for repaint")
	expect(ui.window_visible, "shown window is visible again")
	frame_num += 1
	expect(dui.window_paint(&win, build_frame(&ui, frame_num)), "shown window repaints")
}

// A wake_from_thread event when Config.poll returns false skips building and painting a frame.
wake_poll_skips_when_false :: proc() {
	Poll_State :: struct {
		polls:          int,
		builds:         int,
		builds_at_mark: int,
		builds_after:   int,
		value:          int,
	}
	state: Poll_State
	_ = sdl.SetHint(sdl.HINT_MAC_BACKGROUND_APP, "1")
	config := dui.Config {
		title = "dui wake poll test",
		size = {160, 120},
		hidden = true,
		quit_on_close = true,
		poll_every = 0.01,
		poll = proc(ui: ^dui.UI, data: rawptr) -> bool {
			s := (^Poll_State)(data)
			s.polls += 1
			switch s.polls {
			case 1:
				// Let initial SDL window-creation events drain.
				return false
			case 2:
				s.builds_at_mark = s.builds
				dui.wake_from_thread(ui)
				return false
			case 3, 4, 5:
				// Repeated bare wakes with poll == false must not trigger any UI build.
				dui.wake_from_thread(ui)
				return false
			case 6:
				s.builds_after = s.builds
				s.value = 42
				return true
			case:
				ev := sdl.Event{type = .QUIT}
				_ = sdl.PushEvent(&ev)
				return false
			}
		},
	}
	app :: proc(ui: ^dui.UI, s: ^Poll_State) {
		s.builds += 1
		dui.leaf(ui, {width = dui.fixed(40), height = dui.fixed(40), fill = {u8(s.value), 80, 160, 255}})
	}
	_ = dui.run(config, app, &state)
	expect(
		state.builds_after == state.builds_at_mark,
		fmt.tprintf("bare wakes with poll==false ran %d extra builds", state.builds_after - state.builds_at_mark),
	)
	expect(
		state.builds == state.builds_after + 1,
		fmt.tprintf("poll==true ran %d builds, want 1", state.builds - state.builds_after),
	)
}

main :: proc() {
	{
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
		glyphs_retry_after_budget(&renderer)
		pass_keeps_order(&renderer)
		gpu_region_order(&renderer)
		gpu_box_draws_without_input(&renderer)
		read_later(&renderer)
		renderer_images(&renderer)
		transform_draws(&renderer)
		opacity_group_bounds(&renderer)
		dui.offscreen_destroy(&renderer)
		window_visibility_pauses_paint()
	}
	wake_poll_skips_when_false()

	if failures > 0 do os.exit(1)
	fmt.println("gpu api: all checks passed")
}
