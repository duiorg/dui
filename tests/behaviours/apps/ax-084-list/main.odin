package ax_084_list

import "core:fmt"
import "libs:dui"

State :: struct {
	picked: int,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), width = dui.grow(), height = dui.grow()}) {
		if dui.listbox(ui, &state.picked, {label = "Items", height = dui.grow()}) {
			for i in 0 ..< 500 {
				dui.option(ui, fmt.tprintf("Item %d", i + 1))
			}
		}
	}
}

main :: proc() {
	state := State{}
	dui.run({title = "Long list", size = {480, 320}}, app, &state)
}
