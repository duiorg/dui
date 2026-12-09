package gpu

import "libs:dui"
import sdl "libs:dui/libs/sdl3"

// A region drawn with the app's own pipeline and shader (Metal on macOS, SDL GPU elsewhere); dui
// draws its UI around and over it.
State :: struct {
	animate:    bool,
	generation: u32,
	pipeline:   Pipeline,
}

Uniforms :: struct {
	size: [2]f32,
	time: f32,
	_:    f32,
}

// Runs before dui draws the frame, on dui's GPU device and command buffer. Draws when the
// texture is new or while animating.
prepare :: proc(gpu: ^dui.Gpu_Region, state: ^State) -> bool {
	// A new device generation: the old pipeline went with the old device.
	if state.generation != gpu.generation {
		state.generation = gpu.generation
		state.pipeline = make_pipeline(gpu)
	}
	if state.pipeline == nil || !(gpu.fresh || state.animate) do return false

	uniforms := Uniforms{{f32(gpu.size.x), f32(gpu.size.y)}, f32(sdl.GetTicks()) / 1000, 0}
	record(gpu, state.pipeline, &uniforms)
	return state.animate
}

draw :: proc(ui: ^dui.UI, rect: dui.Rect, state: ^State) {
	dui.region_gpu(ui, prepare, state)
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Your own GPU work in a region")
		_ = dui.checkbox(ui, "Animate", &state.animate)
		region_box := dui.Box {
			width  = dui.grow(),
			height = dui.grow(),
		}
		if dui.region(ui, region_box, draw, state).hovered {
			dui.tooltip(ui, "Drawn by the app's shader")
		}
		if dui.box(
			ui,
			{
				position = .Absolute,
				anchor = {1, 1},
				pivot = {1, 1},
				offset = {-36, -36},
				padding = dui.all(10),
				fill = {255, 255, 255, 230},
				radius = 8,
			},
		) {
			dui.text(ui, "dui above the region")
		}
	}
}

main :: proc() {
	state := State {
		animate = true,
	}
	dui.run({title = "GPU region", size = {720, 520}}, app, &state)
}
