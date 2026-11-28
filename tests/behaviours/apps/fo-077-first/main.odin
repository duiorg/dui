package fo_077_first

import "core:strings"
import "libs:dui"

State :: struct {
	name: strings.Builder,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.button(ui, "First")
		dui.field(ui, &state.name, {label = "Name", autofocus = true, width = dui.fixed(240)})
		dui.button(ui, "Last")
	}
}

main :: proc() {
	state: State
	dui.run({title = "fo-077-first", size = {400, 300}}, app, &state)
}
