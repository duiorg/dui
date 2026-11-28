package ax_167

import "core:slice"
import "libs:dui"

Item :: struct {
	id:   int,
	name: string,
	done: bool,
}

State :: struct {
	items:   [dynamic]Item,
	banner:  bool,
	details: bool,
	hide:    int,
}

// Keyed by item identity, so the row keeps its ID when the list is reordered.
item_row :: proc(ui: ^dui.Context, item: ^Item) {
	dui.scope(ui, item.id)
	dui.checkbox(ui, item.name, &item.done)
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Show banner").clicked do state.banner = !state.banner
			if dui.button(ui, "Reverse").clicked do slice.reverse(state.items[:])
			if dui.button(ui, "Toggle details").clicked do state.details = !state.details
		}
		if state.banner {
			dui.text(ui, "Banner")
		}
		card := dui.Box {
			role    = .Group,
			label   = "Card",
			width   = dui.fixed(240),
			padding = dui.all(12),
			gap     = 6,
		}
		if dui.box(ui, card) {
			dui.text(ui, "Card body")
		}
		if state.details {
			dui.text(ui, "Details shown")
		}
		if state.hide > 0 {
			state.hide -= 1
		} else if dui.button(ui, "Target").clicked {
			state.hide = 1
		}
		if dui.column(ui, {gap = 4, width = dui.grow()}) {
			for &item in state.items {
				item_row(ui, &item)
			}
		}
	}
}

main :: proc() {
	state := State{}
	names := [?]string{"Row 1", "Row 2", "Row 3", "Row 4"}
	for name, i in names {
		append(&state.items, Item{id = i + 1, name = name})
	}
	dui.run({title = "Node IDs", size = {600, 600}}, app, &state)
}
