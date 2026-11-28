package sy_108_menu

import "core:strings"
import "libs:dui"

State :: struct {
	name: strings.Builder,
	grid: bool,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.help_item(ui, "Documentation") {}
	if dui.toolbar(ui, {label = "Window toolbar", window = true}) {
		if dui.toolbar_button(ui, "Back") {}
		if dui.toolbar_toggle(ui, "Grid", &state.grid) {}
	}
	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(16), gap = 12}) {
		dui.field(ui, &state.name, {label = "Name", width = dui.grow()})
		options := dui.menu_button(ui, "Options")
		if dui.menu(ui, options) {
			if dui.menu_item(ui, "Profile", {icon = .Dot}) {}
			if dui.menu_check(ui, "Show grid", &state.grid) {}
			dui.menu_separator(ui)
			if dui.menu_item(ui, "Save as", {shortcut = "⌘⇧⌥⌃S"}) {}
			if dui.menu_item(ui, "Confirm", {shortcut = "⌘Return"}) {}
			if dui.menu_item(ui, "Remove", {shortcut = "Delete"}) {}
			if dui.menu_item(ui, "Previous", {shortcut = "⌘Left"}) {}
			if dui.menu_item(ui, "Refresh", {shortcut = "F5"}) {}
			if dui.menu_item(ui, "Play", {shortcut = "Space"}) {}
			if dui.submenu(ui, "Export") {
				if dui.menu_item(ui, "PNG") {}
			}
		}
	}
}

main :: proc() {
	state := State {
		grid = true,
	}
	dui.run({title = "sy-108-menu", size = {700, 400}}, app, &state)
}
