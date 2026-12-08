package co_001

import "core:fmt"
import "core:strings"
import "libs:dui"

FRUITS := [?]string {
	"Apple",
	"Banana",
	"Blueberry",
	"Cherry",
	"Grape",
	"Lemon",
	"Mango",
	"Orange",
	"Peach",
	"Pear",
	"Plum",
	"Strawberry",
}

COLORS := [?]string{"Red", "Green", "Blue"}

MULTI := [?]string {
	"Kiwi",
	"Melon",
	"Papaya",
	"Fig",
	"Date",
	"Lime",
	"Guava",
	"Lychee",
	"Nectarine",
	"Olive",
	"Quince",
	"Raisin",
	"Satsuma",
	"Tangerine",
	"Ugli",
}

State :: struct {
	fruit:   int,
	pick:    int,
	changes: int,
	clicks:  int,
	opened:  int,
	project: dui.Tree_State,
	multi:   dui.Selection,
	stars:   [len(MULTI)]bool,
	info:    [len(MULTI)]int,
	notes:   [len(MULTI)]strings.Builder,
	action:  string,
}

project_tree :: proc(ui: ^dui.UI, state: ^State) {
	if dui.box(ui, {position = .Absolute, offset = {1090, 24}, width = dui.fixed(260), gap = 8}) {
		dui.heading(ui, "Project")
		if dui.tree(ui, &state.project, {label = "Project", height = dui.fixed(220)}) {
			if dui.tree_item(ui, "Src", {branch = true}) {
				if dui.tree_item(ui, "app", {branch = true}) {
					dui.tree_item(ui, "view.odin")
				}
				dui.tree_item(ui, "util.odin")
			}
			if dui.tree_item(ui, "Docs", {branch = true}) {
				dui.tree_item(ui, "readme.md")
			}
			dui.tree_item(ui, "Notes")
		}
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	// keep the scrollbar off the list corners, so a click there lands on the list's empty space
	ui.styles.scrollbar.end_inset = 12
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {padding = dui.all(24), gap = 10, width = dui.grow()}) {
			dui.heading(ui, "Lists")
			_ = dui.button(ui, "Start")
			dui.text(ui, fmt.tprintf("Changes: %d", state.changes))
			dui.text(ui, fmt.tprintf("Row clicks: %d", state.clicks))
			dui.text(ui, fmt.tprintf("Opened: %d", state.opened))

			if dui.row(ui, {gap = 16, width = dui.grow()}) {
				if dui.column(ui, {gap = 10, width = dui.fixed(260)}) {
					if dui.listbox(ui, &state.fruit, {label = "Fruits", height = dui.fixed(220)}) {
						for fruit in FRUITS {
							result := dui.option(ui, fruit)
							state.changes += int(result.changed)
							if result.clicked && result.by_key {
								state.opened += 1
							} else if result.clicked {
								state.clicks += 1
							}
						}
					}

					if dui.listbox(ui, &state.pick, {label = "Pick", height = dui.fixed(120)}) {
						for color in COLORS {
							result := dui.option(ui, color)
							if result.clicked && result.by_key {
								state.opened += 1
							} else if result.clicked {
								state.clicks += 1
							}
						}
					}
				}
				multi_fruits(ui, state)
			}
			action_text := "No action"
			if state.action != "" {
				action_text = state.action
			}
			dui.text(ui, action_text)
		}
	}
	project_tree(ui, state)
}

multi_fruits :: proc(ui: ^dui.UI, state: ^State) {
	if dui.listbox_multi(
		ui,
		&state.multi,
		{label = "Multi fruits", height = dui.fixed(320), width = dui.fixed(760)},
	) {
		for name, fruit_idx in MULTI {
			dui.scope(ui, name)
			if _, ok := dui.option_row(ui, name, {key = u64(fruit_idx + 1)}); ok {
				if dui.column(ui, {gap = 2, width = dui.grow()}) {
					dui.text(ui, name)
					if fruit_idx % 4 == 2 {
						dui.muted(ui, "In season")
					}
				}
				dui.field(
					ui,
					&state.notes[fruit_idx],
					{label = fmt.tprintf("Rename %s", name), width = dui.fixed(70)},
				)
				dui.checkbox(ui, fmt.tprintf("Star %s", name), &state.stars[fruit_idx])
				if dui.button(ui, fmt.tprintf("Info %s (%d)", name, state.info[fruit_idx]), {size = .Small}).clicked {
					state.info[fruit_idx] += 1
				}
			}
			if dui.context_menu(ui) {
				if dui.menu_item(ui, "Open") {
					state.action = fmt.aprintf("Open %s", name)
				}
				if dui.menu_item(ui, "Copy") {
					state.action = fmt.aprintf("Copy %s", name)
				}
			}
		}
	}
}

main :: proc() {
	state := State {
		pick = -1,
	}
	append(&state.project.expanded, dui.tree_key("Src"))
	dui.run({title = "Lists", size = {1380, 760}}, app, &state)
}
