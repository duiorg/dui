#+build !js
package canvas

import doui "../../doui"
import gpu "../../hosts/gpu"
import host "../../hosts/sdl3"
import "core:math"
import "core:os"
import sdl "vendor:sdl3"

GRID_STEP :: 24
GRID_MIN_PX :: 10
MAX_DOTS :: 20000

grid_dots :: proc(rect: doui.Rect, density: f32, user: rawptr) -> [dynamic]sdl.FRect {
	s := (^State)(user)
	step := GRID_STEP * s.camera.zoom * density
	for step < GRID_MIN_PX * density {
		step *= 2
	}

	world_step := step / (s.camera.zoom * density)
	first_x := math.ceil(s.camera.x / world_step) * world_step
	first_y := math.ceil(s.camera.y / world_step) * world_step
	origin_x := rect.x + (first_x - s.camera.x) * s.camera.zoom * density
	origin_y := rect.y + (first_y - s.camera.y) * s.camera.zoom * density

	dot := max(math.round(1.5 * density), 1)
	dots := make([dynamic]sdl.FRect, 0, 1024, context.temp_allocator)
	for y := origin_y; y < rect.y + rect.h && len(dots) < MAX_DOTS; y += step {
		for x := origin_x; x < rect.x + rect.w; x += step {
			append(&dots, sdl.FRect{math.round(x - dot / 2), math.round(y - dot / 2), dot, dot})
		}
	}
	return dots
}

draw_grid_gpu :: proc(renderer: ^gpu.Renderer, rect: doui.Rect, density: f32, user: rawptr) {
	for dot in grid_dots(rect, density, user) {
		gpu.push_rect(renderer, {dot.x, dot.y, dot.w, dot.h}, {115, 120, 133, 115})
	}
}

draw_grid :: proc(renderer: ^sdl.Renderer, rect: doui.Rect, density: f32, user: rawptr) {
	dots := grid_dots(rect, density, user)
	_ = sdl.SetRenderDrawBlendMode(renderer, {.BLEND})
	_ = sdl.SetRenderDrawColorFloat(renderer, 0.45, 0.47, 0.52, 0.45)
	_ = sdl.RenderFillRects(renderer, raw_data(dots), i32(len(dots)))
}

main :: proc() {
	state: State
	state_init(&state)

	config := host.Config {
		title       = "Canvas",
		size        = {1100, 720},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
		draw_host   = draw_grid,
		draw_gpu    = draw_grid_gpu,
	}

	exit_code := host.run(config, app, &state)
	if exit_code != 0 {
		os.exit(exit_code)
	}
}
