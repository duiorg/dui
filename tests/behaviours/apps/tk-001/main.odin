package tk001

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	name:   strings.Builder,
	arabic: strings.Builder,
	wrap:   strings.Builder,
	lines:  strings.Builder,
	code:   strings.Builder,
	goal:   strings.Builder,
	short:  strings.Builder,
	status: string,
}

shortcuts :: proc(ui: ^dui.UI, state: ^State) {
	if dui.shortcut(ui, {.Ctrl}, .F) {
		state.status = "Find shortcut"
	}
	if dui.shortcut(ui, {.Ctrl}, .B) {
		state.status = "Bold shortcut"
	}
	if dui.shortcut(ui, {.Alt}, .Left) {
		state.status = "Back shortcut"
	}
	if dui.shortcut(ui, {.Alt}, .Right) {
		state.status = "Forward shortcut"
	}
	if dui.shortcut(ui, {}, .Left) {
		state.status = "Plain left shortcut"
	}
	if dui.shortcut(ui, {}, .Right) {
		state.status = "Plain right shortcut"
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	name_id := dui.id(ui, "name")
	shortcuts(ui, state)

	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		dui.heading(ui, "Text field keys")
		if dui.row(ui, {gap = 24, align = .Start}) {
			if dui.column(ui, {gap = 10, width = dui.fixed(300)}) {
				dui.field(ui, &state.name, {id = name_id, label = "Name", width = dui.fixed(300)})
				if ui.focus == name_id && dui.key_pressed(ui, .Up) {
					state.status = "Up reached app"
				}
				if ui.focus == name_id && dui.key_pressed(ui, .Down) {
					state.status = "Down reached app"
				}
				dui.field(
					ui,
					&state.arabic,
					{label = "Arabic", dir = .RTL, width = dui.fixed(300)},
				)
				if dui.button(ui, "Select 2 to 4", {variant = .Secondary}).clicked {
					dui.focus(ui, name_id)
					dui.set_field_selection(ui, name_id, 4, 2)
				}
				if dui.scroll(
					ui,
					dui.Box {
						width = dui.fixed(300),
						height = dui.fixed(44),
						role = .Scroll_Area,
						label = "Strip",
					},
					horizontal = true,
				) {
					if dui.row(ui, {gap = 8}) {
						for i in 0 ..< 30 {
							dui.scope(ui, i)
							dui.text(ui, fmt.tprintf("Cell %d", i + 1))
						}
						dui.text(ui, "Far end")
					}
				}
				dui.text_area(
					ui,
					&state.short,
					{label = "Short", width = dui.fixed(300), rows = 2},
				)
				dui.text(ui, fmt.tprintf("Status: %s", state.status))
			}
			if dui.column(ui, {gap = 10, width = dui.fixed(260)}) {
				dui.text_area(
					ui,
					&state.wrap,
					{label = "Wrap", width = dui.fixed(260), rows = 4, max_rows = 4},
				)
				dui.text_area(
					ui,
					&state.lines,
					{label = "Lines", width = dui.fixed(260), rows = 4, max_rows = 4},
				)
				dui.text_area(
					ui,
					&state.code,
					{label = "Code", width = dui.fixed(260), rows = 3, max_rows = 3},
				)
				dui.text_area(
					ui,
					&state.goal,
					{label = "Goal", width = dui.fixed(260), rows = 4, max_rows = 4},
				)
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "tk-001", size = {900, 760}}, app, &state)
}
