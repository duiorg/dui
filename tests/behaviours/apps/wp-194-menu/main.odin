package menu_test

import "core:fmt"
import "libs:dui"

State :: struct {
	last: string,
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.menubar(ui) {
			if dui.menubar_menu(ui, "File") {
				dui.menu_separator(ui)
				if dui.menu_item(ui, "Open") {
					state.last = "Open"
				}
				dui.menu_separator(ui)
				dui.menu_separator(ui)
				if dui.menu_item(ui, "Export") {
					state.last = "Export"
				}
				dui.menu_separator(ui)
			}
			if dui.menubar_menu(ui, "Edit") {
				if dui.menu_item(ui, "Copy") {
					state.last = "Copy"
				}
				if dui.submenu(ui, "Share", {disabled = true}) {
					if dui.menu_item(ui, "Email") {
						state.last = "Email"
					}
				}
				if dui.menu_item(ui, "Paste", {unavailable = true}) {
					state.last = "Paste"
				}
				dui.tooltip(ui, "Nothing to paste")
			}
			if dui.menubar_menu(ui, "Help", {disabled = true}) {
				if dui.menu_item(ui, "Docs") {
					state.last = "Docs"
				}
			}
		}

		if dui.row(ui, {gap = 12, padding = dui.all(16), align = .Center}) {
			if dui.menu(ui, dui.menu_button(ui, "Sync", {disabled = true})) {
				if dui.menu_item(ui, "Push") {
					state.last = "Push"
				}
			}

			publish := dui.menu_button(ui, "Publish", {disabled = true, focusable = true})
			dui.tooltip(ui, "Publish needs a login")
			if dui.menu(ui, publish) {
				if dui.menu_item(ui, "Web") {
					state.last = "Web"
				}
			}

			if dui.menu(ui, dui.menu_button(ui, "Files")) {
				if dui.menu_item(ui, "&Save") do state.last = "Save"
				if dui.menu_item(ui, "Open") do state.last = "Open"
				if dui.menu_item(ui, "E&xport") do state.last = "Export"
			}

			if dui.menu(ui, dui.menu_button(ui, "Long")) {
				for i in 1 ..= 40 {
					dui.scope(ui, i)
					if dui.menu_item(ui, fmt.tprintf("Item %d", i)) {
						state.last = "Long"
					}
				}
			}
		}

		if dui.box(
			ui,
			{
				width = dui.fixed(360),
				height = dui.fixed(120),
				border = BORDER,
				border_width = 1,
				radius = 8,
				align = .Center,
				justify = .Center,
				role = .Group,
				focusable = true,
				label = "Outer",
			},
		) {
			if dui.box(
				ui,
				{
					width = dui.fixed(200),
					height = dui.fixed(40),
					border = BORDER,
					border_width = 1,
					radius = 8,
					align = .Center,
					justify = .Center,
					role = .Group,
					label = "Row",
				},
			) {
				dui.text(ui, "Row")
			}
			if dui.context_menu(ui) {
				if dui.menu_item(ui, "Row action") {
					state.last = "Row action"
				}
			}
		}

		if dui.context_menu(ui) {
			if dui.menu_item(ui, "Outer action") {
				state.last = "Outer action"
			}
		}

		last_action := state.last
		if state.last == "" {
			last_action = "none"
		}
		dui.text(ui, fmt.tprintf("Last action: %s", last_action))
	}
}

main :: proc() {
	state: State
	dui.run({title = "Menu", size = {600, 560}}, app, &state)
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
