#+build !js
package canvas

import "core:math"
import "core:os"
import "libs:dui"

GRID_STEP :: 24
GRID_MIN_PX :: 10
MAX_DOTS :: 20000

draw_grid :: proc(renderer: ^dui.Renderer, rect: dui.Rect, density: f32, user: rawptr) {
	app_state := (^State)(user)
	camera := app_state.camera

	step := GRID_STEP * camera.zoom * density
	for step < GRID_MIN_PX * density do step *= 2

	world_step := step / (camera.zoom * density)
	first_x := math.ceil(camera.x / world_step) * world_step
	first_y := math.ceil(camera.y / world_step) * world_step
	origin_x := rect.x + (first_x - camera.x) * camera.zoom * density
	origin_y := rect.y + (first_y - camera.y) * camera.zoom * density

	dot := max(math.round(1.5 * density), 1)
	dots := 0
	for y := origin_y; y < rect.y + rect.h && dots < MAX_DOTS; y += step {
		for x := origin_x; x < rect.x + rect.w; x += step {
			dui.push_rect(
				renderer,
				{math.round(x - dot / 2), math.round(y - dot / 2), dot, dot},
				{115, 120, 133, 115},
			)
			dots += 1
		}
	}
}

main :: proc() {
	state: State
	state_init(&state)

	config := dui.Config {
		title       = "Canvas",
		size        = {1100, 720},
		font        = "examples/gallery/assets/Inter-Regular.ttf",
		font_medium = "examples/gallery/assets/Inter-Medium.ttf",
		font_bold   = "examples/gallery/assets/Inter-SemiBold.ttf",
		draw_host   = draw_grid,
	}

	exit_code := dui.run(config, app, &state)
	if exit_code != 0 do os.exit(exit_code)
}
