package wp099_sliders

import "core:strings"
import "libs:dui"

State :: struct {
	name:   strings.Builder,
	volume: f32,
	level:  f32,
	fine:   f32,
	ticks:  f32,
	muted:  f32,
	pitch:  f32,
	height: f32,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow()}) {
		dui.field(ui, &state.name, {label = "Name", width = dui.fixed(300)})
		dui.slider(
			ui,
			&state.volume,
			{
				min = 0,
				max = 100,
				step = 1,
				label = "Volume",
				width = dui.fixed(300),
				default = 40,
				value_tip = true,
			},
		)
		dui.slider(
			ui,
			&state.level,
			{min = 5, max = 95, step = 10, label = "Level", width = dui.fixed(300)},
		)
		dui.slider(
			ui,
			&state.fine,
			{min = 0, max = 1, step = 0.1, label = "Fine", width = dui.fixed(300)},
		)
		dui.slider(
			ui,
			&state.ticks,
			{min = 0, max = 100, step = 25, label = "Ticks", width = dui.fixed(200)},
		)
		dui.slider(
			ui,
			&state.muted,
			{
				min = 0,
				max = 100,
				step = 1,
				label = "Muted",
				disabled = true,
				width = dui.fixed(300),
			},
		)
		dui.slider(
			ui,
			&state.pitch,
			{min = 0, max = 100, step = 1, label = "Pitch", width = dui.fixed(300)},
		)
		dui.slider(
			ui,
			&state.height,
			{
				min = 0,
				max = 100,
				step = 1,
				label = "Height",
				width = dui.fixed(120),
				vertical = true,
			},
		)
	}
}

main :: proc() {
	state := State {
		volume = 40,
		level  = 45,
		muted  = 30,
		pitch  = 50,
	}
	dui.run({title = "Sliders", size = {500, 600}}, app, &state)
}
