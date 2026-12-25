package gpu_test

import dui "../../dui"
import "core:fmt"
import "core:math"

// Boxes and polygons the UI's own widgets don't make, pushed as an app would.

SHAPE_SIZE :: 120

// One instance over white, in a SHAPE_SIZE square.
shape_draw :: proc(renderer: ^dui.Renderer, instance: dui.Instance) -> (pixels: []u8, w: int) {
	target := dui.target_create(renderer, SHAPE_SIZE, SHAPE_SIZE)
	defer dui.texture_destroy(renderer, target)

	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	dui.record_begin(renderer, &batch)
	dui.batch_push(&renderer.batch, instance)
	dui.record_end(renderer, &batch)
	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})

	ok: bool
	pixels, w, _, ok = dui.texture_read(renderer, target)
	image_digest(pixels, w)
	expect(ok, "read")
	if !ok do return make([]u8, SHAPE_SIZE * SHAPE_SIZE * 4, context.temp_allocator), SHAPE_SIZE
	return pixels, w
}

// A red box, or one with a blue border when it has sides: top, right, bottom, left.
shape_box :: proc(rect, radii: [4]f32, sides: [4]f32 = {}, style: u16 = 0) -> dui.Instance {
	instance := dui.Instance {
		rect   = rect,
		radii  = radii,
		clip   = dui.NO_CLIP,
		color0 = RED,
		params = {2, 0, 0, 1},
		meta   = {u8(dui.Instance_Kind.Rect), u8(dui.Instance_Fill.Solid), 0, 0},
	}
	if sides != {} {
		instance.color1 = BLUE
		instance.uv = sides
		instance.params.y = max(sides[0], sides[1], sides[2], sides[3])
		instance.meta[3] = u8(dui.Stroke_Align.Sides)
		instance.extra.y = style
	}
	return instance
}

// Whether a pixel shows color, or doesn't, telling where it is.
expect_shown :: proc(
	pixels: []u8,
	w, x, y: int,
	color: [4]u8,
	what: string,
	loc := #caller_location,
) {
	got := pixel(pixels, w, x, y)
	expect(got == color, fmt.tprintf("%s at %d,%d: %v, not %v", what, x, y, got, color), loc)
}

// A corner as big as the box, beside square ones, is a quarter circle over all of it.
corners_oversized :: proc(renderer: ^dui.Renderer) {
	SIDE :: 100
	// The radius, what it comes to on the box, and the height, 0 for the same as the width.
	cases := [?][3]f32{{SIDE, SIDE, 0}, {SIDE, SIDE, SIDE}, {3 * SIDE, SIDE, 0}, {60, 60, 0}}
	for corner_case in cases {
		for corner_idx in 0 ..< 4 {
			radius := corner_case[1]
			instance := shape_box({0, 0, SIDE, SIDE}, {})
			instance.radii[corner_idx] = corner_case[0]
			instance.radii_y[corner_idx] = corner_case[2]
			pixels, w := shape_draw(renderer, instance)

			wrong := 0
			for y in 0 ..< SIDE {
				for x in 0 ..< SIDE {
					// From the round corner, whichever it is.
					from_left := f32(x) + 0.5
					from_top := f32(y) + 0.5
					if corner_idx == 1 || corner_idx == 2 do from_left = SIDE - from_left
					if corner_idx >= 2 do from_top = SIDE - from_top

					to_center := [2]f32{radius - from_left, radius - from_top}
					outside: f32 = -1
					if to_center.x > 0 && to_center.y > 0 {
						outside = math.hypot(to_center.x, to_center.y) - radius
					}
					if abs(outside) < 0.75 do continue

					expected := RED
					if outside > 0 do expected = WHITE
					if pixel(pixels, w, x, y) != expected do wrong += 1
				}
			}
			expect(
				wrong == 0,
				fmt.tprintf("corner %d of radius %v: %d px wrong", corner_idx, corner_case, wrong),
			)
		}
	}

	// Corners that don't fit shrink alike: a pill whatever its radius says.
	exact, w := shape_draw(renderer, shape_box({10, 10, 100, 20}, 10))
	kept := make([]u8, len(exact), context.temp_allocator)
	copy(kept, exact)
	huge, _ := shape_draw(renderer, shape_box({10, 10, 100, 20}, 999))
	differ := 0
	for value, i in huge {
		if abs(int(value) - int(kept[i])) > 1 do differ += 1
	}
	expect(differ == 0, fmt.tprint("pill of a huge radius", differ, w))
}

// Each axis of an inner corner is its radius less the border beside it.
borders_uneven :: proc(renderer: ^dui.Renderer) {
	// Left 30 and top 10 of a 40 radius: inside, the corner is 10 wide and 30 high.
	SIDES :: [4]f32{10, 10, 10, 30}
	pixels, w := shape_draw(renderer, shape_box({0, 0, 120, 120}, 40, SIDES))
	center := [2]f32{40, 40}
	inner := [2]f32{10, 30}
	wrong := 0
	for y in 10 ..< 40 {
		for x in 30 ..< 40 {
			at := [2]f32{f32(x) + 0.5, f32(y) + 0.5}
			from_center := (center - at) / inner
			reach := math.hypot(from_center.x, from_center.y)
			if abs(reach - 1) < 0.12 do continue

			expected := RED
			if reach > 1 do expected = BLUE
			if pixel(pixels, w, x, y) != expected do wrong += 1
		}
	}
	expect(wrong == 0, fmt.tprint("uneven inner corner, px wrong:", wrong))

	// A side as wide as the radius leaves the inner corner square, though the other is thinner.
	pixels, w = shape_draw(renderer, shape_box({0, 0, 120, 120}, 20, {4, 4, 4, 20}))
	expect_shown(pixels, w, 21, 5, RED, "square inner corner")
	expect_shown(pixels, w, 18, 60, BLUE, "left border")
}

// Along each side of a rounded dashed box, dashes are as long as that side's own width asks.
dashes_uneven :: proc(renderer: ^dui.Renderer) {
	DASHED :: 1
	pixels, w := shape_draw(renderer, shape_box({0, 0, 120, 120}, 8, {4, 4, 4, 12}, DASHED))

	// The longest run of border along a line down or across, off the corners.
	run :: proc(pixels: []u8, w: int, start, step: [2]int) -> int {
		longest := 0
		current := 0
		at := start
		for _ in 0 ..< 90 {
			current += 1
			if pixel(pixels, w, at.x, at.y).b < 128 do current = 0
			longest = max(longest, current)
			at += step
		}
		return longest
	}
	top := run(pixels, w, {15, 2}, {1, 0})
	right := run(pixels, w, {117, 15}, {0, 1})
	left := run(pixels, w, {6, 15}, {0, 1})
	expect(top >= 7 && top <= 9, fmt.tprint("dash of the 4 px top:", top))
	expect(right >= 7 && right <= 9, fmt.tprint("dash of the 4 px right:", right))
	expect(left >= 23 && left <= 25, fmt.tprint("dash of the 12 px left:", left))
}

// Around a rounded box, the first dash starts where the top edge does, past the corner, and the
// first dot is centred there.
dashes_start_at_top_edge :: proc(renderer: ^dui.Renderer) {
	DASHED :: 1
	DOTTED :: 2
	// 4 wide, 20 round: the top edge's centre line is at y 2, from x 20.
	pixels, w := shape_draw(renderer, shape_box({0, 0, 120, 120}, 20, 4, DASHED))
	expect_shown(pixels, w, 18, 2, RED, "gap before the first dash")
	for x in 21 ..< 27 {
		expect_shown(pixels, w, x, 2, BLUE, "first dash")
	}
	expect_shown(pixels, w, 30, 2, RED, "gap after the first dash")

	pixels, w = shape_draw(renderer, shape_box({0, 0, 120, 120}, 20, 4, DOTTED))
	expect_shown(pixels, w, 19, 2, BLUE, "first dot, left half")
	expect_shown(pixels, w, 20, 2, BLUE, "first dot, right half")
	expect_shown(pixels, w, 24, 2, RED, "gap after the first dot")
}

// Two contours apart, or one in the other, whether or not they repeat their first point.
polygon_contours :: proc(renderer: ^dui.Renderer) {
	BREAK :: [2]f32{dui.CONTOUR_BREAK, dui.CONTOUR_BREAK}
	apart_open := [][2]f32 {
		{10, 10},
		{40, 10},
		{40, 40},
		{10, 40},
		BREAK,
		{70, 70},
		{110, 70},
		{110, 110},
		{70, 110},
	}
	apart_closed := [][2]f32 {
		{10, 10},
		{40, 10},
		{40, 40},
		{10, 40},
		{10, 10},
		BREAK,
		{70, 70},
		{110, 70},
		{110, 110},
		{70, 110},
		{70, 70},
		BREAK,
	}
	nested := [][2]f32 {
		{10, 10},
		{110, 10},
		{110, 110},
		{10, 110},
		BREAK,
		{40, 40},
		{80, 40},
		{80, 80},
		{40, 80},
	}

	in_square :: proc(x, y, lo, hi: int) -> bool {
		return x >= lo && x < hi && y >= lo && y < hi
	}

	for points in ([][][2]f32{apart_open, apart_closed}) {
		for evenodd in ([]bool{false, true}) {
			pixels, w := polygon_draw(renderer, points, evenodd)
			wrong := 0
			for y in 0 ..< SHAPE_SIZE {
				for x in 0 ..< SHAPE_SIZE {
					expected := WHITE
					if in_square(x, y, 10, 40) || in_square(x, y, 70, 110) do expected = RED
					if pixel(pixels, w, x, y) != expected do wrong += 1
				}
			}
			expect(
				wrong == 0,
				fmt.tprintf(
					"contours apart, %d points, evenodd %v: %d px wrong",
					len(points),
					evenodd,
					wrong,
				),
			)
		}
	}

	pixels, w := polygon_draw(renderer, nested, true)
	expect_shown(pixels, w, 60, 60, WHITE, "evenodd hole")
	expect_shown(pixels, w, 25, 25, RED, "around the hole")
	pixels, w = polygon_draw(renderer, nested, false)
	expect_shown(pixels, w, 60, 60, RED, "nonzero, both the same way round")
}

// A red layer clipped by an effect record with a polygon (gpu.wgsl layer_effects).
polygon_draw :: proc(
	renderer: ^dui.Renderer,
	points: [][2]f32,
	evenodd: bool,
) -> (
	pixels: []u8,
	w: int,
) {
	EFFECT_POLYGON :: 8
	// Flags, mask, paint and polygon, then the color matrix.
	RECORD_WORDS :: 24
	LAYER_EFFECTS :: 2

	layer := dui.target_create(renderer, SHAPE_SIZE, SHAPE_SIZE)
	defer dui.texture_destroy(renderer, layer)
	empty: dui.Batch
	dui.batch_init(&empty, context.allocator)
	defer dui.batch_destroy(&empty)
	dui.draw_batch(renderer, &empty, layer, clear = RED)

	words := &renderer.store.bands
	record := u32(len(words))
	polygon := record + RECORD_WORDS
	append(words, EFFECT_POLYGON, 0, 0, polygon)
	for _ in 4 ..< RECORD_WORDS {
		append(words, 0)
	}
	head := u32(len(points))
	if evenodd do head |= 1 << 16
	append(words, head)
	for point in points {
		append(words, transmute(u32)point.x, transmute(u32)point.y)
	}

	target := dui.target_create(renderer, SHAPE_SIZE, SHAPE_SIZE)
	defer dui.texture_destroy(renderer, target)
	batch: dui.Batch
	dui.batch_init(&batch, context.allocator)
	defer dui.batch_destroy(&batch)

	dui.record_begin(renderer, &batch)
	slot := dui.batch_slot(&renderer.batch, layer)
	instance := dui.Instance {
		rect    = {0, 0, SHAPE_SIZE, SHAPE_SIZE},
		clip    = dui.NO_CLIP,
		uv      = {0, 0, SHAPE_SIZE, SHAPE_SIZE},
		// Device px to the polygon's: the identity, no shift, one to one.
		radii   = {1, 0, 0, 1},
		radii_y = {0, 0, 1, 0},
		color0  = {u8(record), u8(record >> 8), u8(record >> 16), u8(record >> 24)},
		params  = {0, 0, 0, 1},
		meta    = {u8(dui.Instance_Kind.Layer), 0, slot, LAYER_EFFECTS},
	}
	dui.batch_push(&renderer.batch, instance)
	dui.record_end(renderer, &batch)
	dui.draw_batch(renderer, &batch, target, clear = dui.Color{255, 255, 255, 255})

	ok: bool
	pixels, w, _, ok = dui.texture_read(renderer, target)
	image_digest(pixels, w)
	expect(ok, "read")
	if !ok do return make([]u8, SHAPE_SIZE * SHAPE_SIZE * 4, context.temp_allocator), SHAPE_SIZE
	return pixels, w
}
