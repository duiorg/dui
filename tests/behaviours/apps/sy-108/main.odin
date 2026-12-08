package sy_108

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	name:   strings.Builder,
	clicks: int,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(
		ui,
		{width = dui.grow(), height = dui.grow(), role = .Group, label = "Content"},
	) {
		if dui.column(ui, {width = dui.grow(), padding = dui.all(16), gap = 12}) {
			dui.heading(ui, "Window content")
			dui.field(ui, &state.name, {label = "Name", width = dui.grow()})
			if dui.button(ui, "Primary").clicked {
				state.clicks += 1
			}
			dui.text(ui, fmt.tprintf("Clicks %d", state.clicks))
			if dui.scroll(
				ui,
				{
					width = dui.grow(),
					height = dui.fixed(200),
					gap = 4,
					role = .Scroll_Area,
					label = "List",
				},
			) {
				for i in 1 ..= 100 {
					dui.text(ui, fmt.tprintf("Row %d", i), {key = u64(i)})
				}
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "sy-108", size = {800, 600}, restore = true}, app, &state)
}
