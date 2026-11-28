package fo_077_route

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	go, enter, x, committed: int,
	name:                    strings.Builder,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.shortcut(ui, {}, .Enter) {
		state.enter += 1
	}
	if dui.shortcut(ui, {}, .X) {
		state.x += 1
	}

	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow(), height = dui.grow()}) {
		dui.text(ui, fmt.tprintf("Window enter: %d", state.enter))
		dui.text(ui, fmt.tprintf("Window x: %d", state.x))
		dui.text(ui, fmt.tprintf("Committed: %d", state.committed))
		dui.text(ui, fmt.tprintf("Go: %d", state.go))
		if dui.button(ui, "Go").clicked {
			state.go += 1
		}
		name_field := dui.field(ui, &state.name, {label = "Name", width = dui.fixed(240)})
		if name_field.committed {
			state.committed += 1
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "fo-077-route", size = {500, 300}}, app, &state)
}
