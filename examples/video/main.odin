// A six second video about dui, written with dui: mise run example video
package main

import "core:math"
import "core:os"
import "libs:dui"
import "libs:video"

code := `scene :: proc(ui: ^dui.UI, t: f64) { ... }

video.render({seconds = 6, out = "dui.mp4"}, scene)`

FEATURES := [?]string{"Focus", "Text selection", "IME", "Menus", "Drag and drop", "Accessibility"}

BOUNCY :: dui.Spring {
	stiffness = 180,
	damping   = 16,
}

INK :: dui.Color{244, 245, 255, 255}
MUTED :: dui.Color{165, 173, 207, 255}

// Rises into place from below while it fades in.
rise :: proc(t, start: f64, distance: f32) -> dui.Box {
	return {
		translate = {0, distance * (1 - video.spring(t, start, BOUNCY))},
		opacity = video.fade(video.ramp(t, start, 0.35)),
		align = .Center,
	}
}

scene :: proc(ui: ^dui.UI, t: f64) {
	background := dui.Box {
		width    = dui.grow(),
		height   = dui.grow(),
		gradient = dui.linear_gradient(
			135 + 25 * f32(math.sin(t * 0.7)),
			dui.rgb(0x0a0c16),
			dui.rgb(0x2a1b5e),
		),
		align    = .Center,
		justify  = .Center,
	}
	if dui.column(ui, background) {
		lift := video.spring(t, 3.0)
		if dui.column(ui, {align = .Center, gap = 28, translate = {0, -200 * lift}}) {
			if dui.box(ui, rise(t, 0.15, 160)) {
				dui.text(ui, "dui", {size = 340, weight = .Bold, color = INK})
			}
			if dui.box(ui, rise(t, 0.6, 60)) {
				dui.text(
					ui,
					"Immediate-mode UI for Odin that behaves like the web",
					{size = 48, color = MUTED},
				)
			}
			if dui.row(ui, {gap = 18, padding = {top = 36}}) {
				for feature, feature_idx in FEATURES {
					chip := rise(t, 1.3 + 0.11 * f64(feature_idx), 90)
					chip.padding = dui.pad(30, 16)
					chip.radius = 40
					chip.fill = {255, 255, 255, 22}
					chip.border = {255, 255, 255, 50}
					chip.border_width = 2
					chip.key = u64(feature_idx)
					if dui.box(ui, chip) {
						dui.text(ui, feature, {size = 30, weight = .Medium, color = INK})
					}
				}
			}
		}

		card := rise(t, 3.1, 220)
		card.position = .Absolute
		card.anchor = {0.5, 1}
		card.pivot = {0.5, 1}
		card.offset = {0, -80}
		card.width = dui.fixed(1100)
		card.height = dui.fixed(220)
		card.padding = dui.all(44)
		card.align = .Start
		card.radius = 24
		card.fill = {6, 7, 14, 255}
		card.border = {255, 255, 255, 36}
		card.border_width = 2
		card.shadow = {
			color  = {0, 0, 0, 140},
			offset = {0, 30},
			blur   = 70,
		}
		if dui.box(ui, card) {
			typed := int(f32(len(code)) * video.ramp(t, 3.5, 1.7, dui.LINEAR))
			dui.text(ui, code[:typed], {size = 32, mono = true, color = INK, line_height = 46})
		}
	}
}

main :: proc() {
	out := os.args[1] if len(os.args) > 1 else "build/dui.mp4"
	if !video.render({seconds = 6, out = out}, scene) do os.exit(1)
}
