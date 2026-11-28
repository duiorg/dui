package ax_084

import "libs:dui"

State :: struct {
	plan: int,
	bold: bool,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow()}) {
		dui.radio_group(ui, &state.plan, {"Free", "Pro", "Team"}, {label = "Plan"})
		bar := dui.Box {
			dir   = .Row,
			gap   = 4,
			role  = .Toolbar,
			label = "Formatting",
		}
		if dui.box(ui, bar) {
			if dui.button(ui, "Bold", {size = .Small, selected = state.bold}).clicked {
				state.bold = !state.bold
			}
			dui.button(ui, "Italic", {size = .Small})
		}
	}
}

main :: proc() {
	state := State{}
	dui.run({title = "Groups", size = {480, 320}}, app, &state)
}
