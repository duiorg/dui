package wp_289

import "core:fmt"
import "core:strings"
import "libs:dui"

State :: struct {
	open:  bool,
	notes: strings.Builder,
	files: dui.Tree_State,
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(8), gap = 12, width = dui.grow(), height = dui.grow()}) {
		if dui.row(ui, {gap = 8, width = dui.grow()}) {
			dui.button(ui, "Top")
			dui.tooltip(ui, "Top tooltip")
			if dui.box(ui, {width = dui.grow()}) {}
			dui.button(ui, "Right edge")
			dui.tooltip(ui, "Right edge tooltip, long enough to run past the window edge")
		}

		if dui.row(ui, {gap = 8, width = dui.grow()}) {
			if dui.box(ui, {width = dui.grow()}) {}
			dui.button(ui, "Middle")
			dui.tooltip(ui, "Centre tip")
			if dui.box(ui, {width = dui.grow()}) {}
		}

		if dui.row(ui, {gap = 8}) {
			dui.button(ui, "Edge")
			dui.tooltip(ui, "Edge tooltip, long enough that it needs clamping at the side")
			dui.button(ui, "Locked", {disabled = true})
			dui.tooltip(ui, "Locked tip")
			actions := dui.menu_button(ui, "Actions")
			dui.tooltip(ui, "Actions tip")
			if dui.menu(ui, actions) {
				if dui.menu_item(ui, "Copy") {}
				dui.tooltip(ui, "Copy the selection")
				if dui.menu_item(ui, "Paste") {}
				dui.tooltip(ui, "Paste the clipboard")
			}
		}

		if dui.row(ui, {gap = 8}) {
			if dui.box(ui, {padding = dui.all(12)}) {
				dui.tooltip(ui, "Outer tip")
				dui.button(ui, "Inner")
				dui.tooltip(ui, "Inner tip")
			}
		}

		if dui.disclosure(ui, "Details", &state.open) {
			dui.field(ui, &state.notes, {label = "Notes", width = dui.grow()})
		}

		if dui.row(ui, {gap = 12}) {
			if dui.scroll(
				ui,
				{
					width = dui.fixed(300),
					height = dui.fixed(120),
					padding = dui.all(8),
					gap = 4,
					role = .Scroll_Area,
					label = "Scroll",
				},
			) {
				for i in 1 ..= 40 {
					if i == 3 {
						dui.button(ui, "Scroll tip", {key = u64(i)})
						dui.tooltip(ui, "Scroll tip")
					} else {
						dui.text(ui, fmt.tprintf("Line %d", i), {key = u64(i)})
					}
				}
			}
			if dui.tree(
				ui,
				&state.files,
				{label = "Files", width = dui.fixed(220), height = dui.fixed(160)},
			) {
				if dui.tree_item(ui, "Sources", {branch = true}) {
					if dui.tree_item(ui, "dui", {branch = true}) {
						dui.tree_item(ui, "a11y.odin")
					}
					if dui.tree_item(ui, "libs", {branch = true}) {
						dui.tree_item(ui, "sdl3")
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "wp-289", size = {600, 560}}, app, &state)
}
