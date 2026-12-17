package gpu_test

import dui "../../dui"
import dt "../../dui/testing"
import "core:fmt"
import "core:math"

// Box.transform on the GPU: in place for 2D, through a warped layer for perspective.

SIZE :: 128
BOX :: dui.Rect{34, 34, 60, 60}

Transform_App :: struct {
	transform: dui.Transform,
	child:     dui.Transform,
	opacity:   f32,
	text:      bool,
}

transform_app :: proc(ui: ^dui.UI, data: rawptr) {
	app := (^Transform_App)(data)
	card := dui.Box {
		position  = .Absolute,
		offset    = {BOX.x, BOX.y},
		width     = dui.fixed(BOX.w),
		height    = dui.fixed(BOX.h),
		fill      = {255, 0, 0, 255},
		transform = app.transform,
	}
	if dui.box(ui, card) {
		if app.child != {} || app.opacity > 0 {
			dui.leaf(
				ui,
				{
					position = .Absolute,
					offset = {20, 20},
					width = dui.fixed(20),
					height = dui.fixed(20),
					fill = {0, 0, 255, 255},
					transform = app.child,
					opacity = app.opacity,
				},
			)
		}
		if app.text {
			dui.text(ui, "Hi", {size = 24, color = {0, 0, 0, 255}})
		}
	}
}

render_transform :: proc(renderer: ^dui.Renderer, app: ^Transform_App) -> (pixels: []u8, w: int) {
	harness: dt.Harness
	dt.start(&harness, transform_app, app, {SIZE, SIZE})
	defer dt.stop(&harness)

	target := dui.offscreen_render(
		renderer,
		harness.out.commands,
		SIZE,
		SIZE,
		{255, 255, 255, 255},
	)
	ok: bool
	pixels, w, _, ok = dui.texture_read(renderer, target)
	image_digest(pixels, w)
	expect(ok, "read")
	if !ok do return make([]u8, SIZE * SIZE * 4, context.temp_allocator), SIZE
	return
}

// Where the card's corner lands through its transform.
corner :: proc(t: dui.Transform, at: dui.Vec2) -> dui.Vec2 {
	m, _ := dui.transform_matrix(t, BOX)
	p, _ := dui.mat3_point(m, at)
	return p
}

RED :: [4]u8{255, 0, 0, 255}
WHITE :: [4]u8{255, 255, 255, 255}
BLUE :: [4]u8{0, 0, 255, 255}

transform_draws :: proc(renderer: ^dui.Renderer) {
	{
		// Turned 45 degrees: a diamond, whose tips reach past the square and whose corners are gone.
		app := Transform_App {
			transform = {rotate = math.PI / 4},
		}
		pixels, w := render_transform(renderer, &app)
		expect(pixel(pixels, w, 64, 64) == RED, "rotate: centre")
		expect(
			pixel(pixels, w, 64, 30) == RED,
			fmt.tprint("rotate: top tip", pixel(pixels, w, 64, 30)),
		)
		expect(
			pixel(pixels, w, 36, 36) == WHITE,
			fmt.tprint("rotate: corner", pixel(pixels, w, 36, 36)),
		)
	}
	{
		// Scaled 1.5 about the top-left corner: it grows right and down only.
		app := Transform_App {
			transform = {scale = {1.5, 1.5}, origin = {-0.5, -0.5}},
		}
		pixels, w := render_transform(renderer, &app)
		expect(pixel(pixels, w, 120, 120) == RED, "scale: grown corner")
		expect(pixel(pixels, w, 30, 30) == WHITE, "scale: origin kept")
	}
	{
		// Turned away on y in perspective: the left edge comes closer and grows, the right shrinks.
		t := dui.Transform {
			rotate_y    = math.PI / 3,
			perspective = 150,
		}
		app := Transform_App {
			transform = t,
		}
		pixels, w := render_transform(renderer, &app)
		left_top := corner(t, {BOX.x, BOX.y})
		right_top := corner(t, {BOX.x + BOX.w, BOX.y})
		expect(left_top.y < BOX.y - 4, fmt.tprint("perspective: near edge taller", left_top))
		expect(right_top.y > BOX.y + 4, fmt.tprint("perspective: far edge shorter", right_top))
		expect(
			pixel(pixels, w, 64, 64) == RED,
			fmt.tprint("perspective: centre", pixel(pixels, w, 64, 64)),
		)
		near := pixel(pixels, w, int(left_top.x) + 3, int(BOX.y) - 2)
		expect(near == RED, fmt.tprint("perspective: past the top on the near side", near))
		far := pixel(pixels, w, int(right_top.x) - 3, int(BOX.y) + 2)
		expect(far == WHITE, fmt.tprint("perspective: inside the top on the far side", far))
	}
	{
		// Its back to the viewer: hidden with backface_hidden, mirrored without.
		app := Transform_App {
			transform = {rotate_y = math.PI * 0.9, perspective = 400, backface_hidden = true},
		}
		pixels, w := render_transform(renderer, &app)
		expect(pixel(pixels, w, 64, 64) == WHITE, "backface hidden")
		app.transform.backface_hidden = false
		pixels, w = render_transform(renderer, &app)
		expect(pixel(pixels, w, 64, 64) == RED, "backface shown")
	}
	{
		// A turned child in a card in perspective, and one in a layer of its own with opacity.
		app := Transform_App {
			transform = {rotate_x = 0.4, perspective = 300},
			child = {rotate = 0.3},
		}
		pixels, w := render_transform(renderer, &app)
		inner := corner(app.transform, {BOX.x + 30, BOX.y + 30})
		expect(
			pixel(pixels, w, int(inner.x), int(inner.y)) == BLUE,
			fmt.tprint("nested: child", inner, pixel(pixels, w, int(inner.x), int(inner.y))),
		)

		app.child = {}
		app.opacity = 0.5
		pixels, w = render_transform(renderer, &app)
		mixed := pixel(pixels, w, int(inner.x), int(inner.y))
		expect(
			mixed.r > 100 && mixed.r < 160 && mixed.b > 100 && mixed.b < 160,
			fmt.tprint("opacity inside a warp", mixed),
		)
	}
	{
		// Text turns with its box.
		app := Transform_App {
			transform = {rotate = 0.5},
			text = true,
		}
		pixels, w := render_transform(renderer, &app)
		dark := 0
		for y in 30 ..< 100 {
			for x in 30 ..< 100 {
				if pixel(pixels, w, x, y).r < 100 do dark += 1
			}
		}
		expect(dark > 20, fmt.tprint("rotated text drawn", dark))
	}
}
