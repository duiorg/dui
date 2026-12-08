// A short scene with everything that could come out differently when the renderer changes.
// tests/video.nu renders it and compares the frames.
package video_test

import dui "../../dui"
import video "../../video"
import "core:fmt"
import "core:os"

SECONDS :: 4
FPS :: 30

scene :: proc(ui: ^dui.UI, t: f64) {
	background := dui.Box {
		width    = dui.grow(),
		height   = dui.grow(),
		padding  = dui.all(24),
		gap      = 12,
		gradient = dui.linear_gradient(135 + 40 * f32(t), dui.rgb(0x0a0c16), dui.rgb(0x2a1b5e)),
	}
	if dui.column(ui, background) {
		// New glyphs keep arriving.
		dui.text(ui, fmt.tprintf("frame %.3f", t), {size = 32, color = {244, 245, 255, 255}})

		// A transition keeps state from frame to frame.
		if dui.box(
			ui,
			{
				width = dui.fixed(80),
				height = dui.fixed(32),
				radius = 16,
				fill = {255, 200, 80, 255},
				translate = {300 if t > 1.5 else 0, 0},
				transition = {duration = 1.2, properties = {.Translate}},
			},
		) {}

		// See-through over see-through, with a shadow.
		if dui.box(
			ui,
			{
				width = dui.fixed(360),
				height = dui.fixed(70),
				padding = dui.all(16),
				radius = 20,
				fill = {255, 255, 255, 40},
				border = {255, 255, 255, 90},
				border_width = 2,
				opacity = video.fade(video.ramp(t, 0.2, 1)),
				shadow = {color = {0, 0, 0, 140}, offset = {0, 12}, blur = 30},
			},
		) {
			dui.text(ui, "Immediate mode", {size = 24, color = {165, 173, 207, 255}})
		}

		stripe(ui, t)

		// An image that loads in the middle of the video.
		if t > 2.2 {
			dui.image(
				ui,
				"examples/gallery/assets/landscape.png",
				{width = dui.fixed(160), height = dui.fixed(90), radius = 8},
			)
		}
	}
}

main :: proc() {
	options := video.Options {
		size    = {640, 360},
		fps     = FPS,
		seconds = SECONDS,
		out     = os.args[1],
	}
	if !video.render(options, scene) do os.exit(1)
}
