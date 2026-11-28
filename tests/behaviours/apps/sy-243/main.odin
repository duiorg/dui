// A global shortcut is exclusive system-wide, so it lives in its own app: parallel runs of a
// shared app would hold it for each other.
package sy_243

import "core:fmt"
import "libs:dui"

State :: struct {
	last: string,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.global_shortcut(ui, {.Cmd, .Shift}, .G) {
		state.last = "Global"
	}
	if dui.column(ui, {padding = dui.all(8), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.text(ui, fmt.tprintf("Last: %s", state.last))
	}
}

main :: proc() {
	state: State
	dui.run({title = "sy-243", size = {400, 200}}, app, &state)
}
