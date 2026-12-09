package fo_077_keys

import "core:fmt"
import "core:strings"
import "libs:dui"

Chip :: struct {
	name: string,
}

State :: struct {
	go, docs, armed, armed_fired, window_left, window_x:              int,
	cmd_k, closed, undone, row_clicks, row_deletes, dropped, commits: int,
	name, draft, search:                                              strings.Builder,
	pick:                                                             int,
	side_on:                                                          bool,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {}, .Left) {
		state.window_left += 1
	}
	if dui.shortcut(ui, {}, .X) {
		state.window_x += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .K) {
		state.cmd_k += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .W) {
		state.closed += 1
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .Z) {
		state.undone += 1
	}
	if state.armed > 0 && dui.shortcut(ui, {}, .K) {
		state.armed_fired += 1
	}

	if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 12, wrap = true}) {
			dui.text(ui, fmt.tprintf("Window left: %d", state.window_left))
			dui.text(ui, fmt.tprintf("Window x: %d", state.window_x))
			dui.text(ui, fmt.tprintf("Cmd k: %d", state.cmd_k))
			dui.text(ui, fmt.tprintf("Close: %d", state.closed))
			dui.text(ui, fmt.tprintf("Undo: %d", state.undone))
			dui.text(ui, fmt.tprintf("K fired: %d", state.armed_fired))
			dui.text(ui, fmt.tprintf("Committed: %d", state.commits))
			dui.text(ui, fmt.tprintf("Row: %d", state.row_clicks))
			dui.text(ui, fmt.tprintf("Delete A: %d", state.row_deletes))
			dui.text(ui, fmt.tprintf("Dropped: %d", state.dropped))
			dui.text(ui, fmt.tprintf("Go: %d", state.go))
			dui.text(ui, fmt.tprintf("Docs opened: %d", state.docs))
			space_label: string = "Space held: no"
			if dui.key_down(ui, .Space) {
				space_label = "Space held: yes"
			}
			dui.text(ui, space_label)
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Go").clicked do state.go += 1
			if dui.link(ui, "Docs").clicked do state.docs += 1
			if dui.button(ui, "Arm").clicked do state.armed = 1

			dui.button(ui, "Chip")
			dui.drag_source(ui, Chip{name = "chip"})
			dui.button(ui, "Bin")
			if _, ok := dui.drop_target(ui, Chip); ok {
				state.dropped += 1
			}
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			row := dui.Box {
				dir       = .Row,
				gap       = 8,
				align     = .Center,
				padding   = dui.all(6),
				radius    = 6,
				clickable = true,
				focusable = true,
				role      = .Button,
				label     = "Row A",
			}
			if dui.box(ui, row) {
				dui.text(ui, "Row A")
				if dui.button(ui, "Delete A").clicked {
					state.row_deletes += 1
				}
			}
			if dui.interact(ui, ui.last_id).clicked {
				state.row_clicks += 1
			}
		}

		if dui.row(ui, {gap = 8, align = .End}) {
			name_field := dui.field(ui, &state.name, {label = "Name", width = dui.fixed(240)})
			if name_field.committed {
				state.commits += 1
			}
			dui.field(
				ui,
				&state.draft,
				{label = "Draft", revert_on_escape = true, width = dui.fixed(200)},
			)
			dui.field(
				ui,
				&state.search,
				{label = "Search", revert_on_escape = true, width = dui.fixed(200)},
			)
		}

		if dui.row(ui, {gap = 8}) {
			if dui.listbox(
				ui,
				&state.pick,
				{label = "Pick", height = dui.fixed(90), width = dui.fixed(160)},
			) {
				dui.option(ui, "Apple")
				dui.option(ui, "Xray")
				dui.option(ui, "Zebra")
			}
		}

		if dui.row(ui, {gap = 8}) {
			for pane in ([3]string{"Sidebar", "Content", "Toolbar"}) {
				if dui.box(
					ui,
					dui.Box {
						role = .Group,
						label = pane,
						padding = dui.all(6),
						gap = 4,
						border = {120, 120, 120, 255},
						border_width = 1,
					},
				) {
					dui.button(ui, fmt.tprintf("%s button", pane))
				}
			}
		}

		if dui.scroll(
			ui,
			dui.Box {
				width = dui.fixed(300),
				height = dui.fixed(120),
				role = .Scroll_Area,
				label = "Log",
			},
			keys = .Page,
		) {
			for i in 1 ..= 40 {
				dui.scope(ui, i)
				dui.text(ui, fmt.tprintf("Line %d", i))
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "fo-077-keys", size = {900, 1100}}, app, &state)
}
