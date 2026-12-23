package gpu_test

import dui "../../dui"
import "core:fmt"

// Layers opened by hand in a batch: at a scale, in textures of the caller's, and with a reach.

NO_CLIP :: [4]f32{-1e6, -1e6, 2e6, 2e6}
GREEN :: [4]u8{0, 255, 0, 255}
CLEAR :: [4]u8{}

// Draws texture, whose texels hold rect at scale, over rect.
layer_push :: proc(batch: ^dui.Batch, texture: dui.Texture, rect: [4]f32, scale: f32 = 1) {
	instance := dui.Instance {
		rect   = rect,
		clip   = NO_CLIP,
		uv     = {0, 0, rect[2] * scale, rect[3] * scale},
		color0 = {255, 255, 255, 255},
		params = {0, 0, 0, 1},
		meta   = {u8(dui.Instance_Kind.Layer), 0, dui.batch_slot(batch, texture), 0},
	}
	dui.batch_push(batch, instance)
}

expect_pixel :: proc(
	pixels: []u8,
	w, x, y: int,
	want: [4]u8,
	what: string,
	loc := #caller_location,
) {
	got := pixel(pixels, w, x, y)
	expect(got == want, fmt.tprint(what, got), loc)
}

// Two layers right after each other, over a square drawn before them: one at half scale in a
// texture of its own, one at full size in its depth's.
layers_scaled_and_kept :: proc(renderer: ^dui.Renderer) {
	HALF :: [4]f32{16, 0, 32, 32}
	FULL :: [4]f32{16, 40, 16, 16}

	target := dui.target_create(renderer, 64, 64)
	defer dui.texture_destroy(renderer, target)
	kept := dui.target_create(renderer, 32, 32)
	defer dui.texture_destroy(renderer, kept)
	full := dui.layer_texture(renderer, 1, 16, 16)
	expect(full != 0, "layer texture")

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	dui.record_begin(renderer, &batch)
	dui.push_rect(renderer, {0, 0, 8, 8}, {0, 255, 0, 255})

	dui.batch_layer(&renderer.batch, 1, HALF, scale = 0.5, target = kept)
	dui.push_rect(renderer, {16, 0, 16, 32}, {255, 0, 0, 255})
	dui.batch_layer(&renderer.batch, -1)

	dui.batch_layer(&renderer.batch, 2, FULL)
	dui.push_rect(renderer, {16, 40, 8, 16}, {0, 0, 255, 255})
	dui.batch_layer(&renderer.batch, -1)

	layer_push(&renderer.batch, kept, HALF, 0.5)
	layer_push(&renderer.batch, full, FULL)
	dui.record_end(renderer, &batch)

	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})
	pixels, w, _, ok := dui.texture_read(renderer, target)
	image_digest(pixels, w)
	expect(ok, "read")
	if !ok do return

	expect_pixel(pixels, w, 4, 4, GREEN, "drawn before the layers")
	expect_pixel(pixels, w, 20, 16, RED, "scaled layer")
	expect_pixel(pixels, w, 42, 16, WHITE, "scaled layer: empty half")
	expect_pixel(pixels, w, 18, 48, BLUE, "full layer")
	expect_pixel(pixels, w, 30, 48, WHITE, "full layer: empty half")

	texels, texels_w, _, texels_ok := dui.texture_read(renderer, kept)
	image_digest(texels, texels_w)
	expect(texels_ok, "read kept")
	if !texels_ok do return

	expect_pixel(texels, texels_w, 4, 14, RED, "kept texture: half size")
	expect_pixel(texels, texels_w, 11, 8, CLEAR, "kept texture: empty half")

	// The kept texture again, in a later frame that doesn't draw into it.
	dui.batch_begin(&batch)
	layer_push(&batch, kept, HALF, 0.5)
	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})
	pixels, w, _, ok = dui.texture_read(renderer, target)
	image_digest(pixels, w)
	expect(ok, "read again")
	if !ok do return

	expect_pixel(pixels, w, 20, 16, RED, "kept for a later frame")
	expect_pixel(pixels, w, 4, 4, WHITE, "only the kept layer")
}

// Under a scissor, a layer is drawn where it shows and as far around that as its readers look.
layer_reach_under_scissor :: proc(renderer: ^dui.Renderer) {
	ALL :: [4]f32{0, 0, 64, 64}

	target := dui.target_create(renderer, 64, 64)
	defer dui.texture_destroy(renderer, target)
	kept := dui.target_create(renderer, 64, 64)
	defer dui.texture_destroy(renderer, kept)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)
	buffer: dui.Gpu_Buffer
	defer dui.buffer_destroy(renderer, &buffer)

	dui.record_begin(renderer, &batch)
	renderer.batch.reach = 12
	dui.batch_layer(&renderer.batch, 1, ALL, target = kept)
	renderer.batch.reach = 0
	dui.push_rect(renderer, {0, 0, 64, 64}, {255, 0, 0, 255})
	dui.batch_layer(&renderer.batch, -1)
	layer_push(&renderer.batch, kept, ALL)
	dui.record_end(renderer, &batch)
	dui.buffer_upload(renderer, &buffer, &batch)

	opened := dui.pass_begin(
		renderer,
		target,
		clear = dui.Color{255, 255, 255, 255},
		buffer = &buffer,
	)
	expect(opened, "pass")
	scissored := dui.pass_scissor(renderer, {32, 0, 32, 64})
	dui.draw_commands(renderer, batch.commands[:])
	dui.pass_end(renderer)
	if !scissored do return

	pixels, w, _, ok := dui.texture_read(renderer, target)
	expect(ok, "read")
	if !ok do return

	expect_pixel(pixels, w, 40, 32, RED, "inside the scissor")
	expect_pixel(pixels, w, 24, 32, WHITE, "outside the scissor")

	texels, texels_w, _, texels_ok := dui.texture_read(renderer, kept)
	expect(texels_ok, "read kept")
	if !texels_ok do return

	expect_pixel(texels, texels_w, 24, 32, RED, "within reach of the scissor")
	expect_pixel(texels, texels_w, 8, 32, CLEAR, "past the reach")
}

// The GPU's own time adds up as frames finish. Only Metal tells.
gpu_time_counted :: proc(renderer: ^dui.Renderer) {
	target := dui.target_create(renderer, 512, 512)
	defer dui.texture_destroy(renderer, target)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	dui.record_begin(renderer, &batch)
	dui.push_rect(renderer, {0, 0, 512, 512}, {255, 0, 0, 255})
	dui.record_end(renderer, &batch)

	before := renderer.sched.gpu_ms
	for _ in 0 ..< 3 {
		dui.draw_batch(renderer, &batch, target)
		_, _, _, ok := dui.texture_read(renderer, target)
		expect(ok, "read")
	}
	spent := renderer.sched.gpu_ms - before
	expect(spent > 0 && spent < 1000, fmt.tprint("gpu time", spent))
}
