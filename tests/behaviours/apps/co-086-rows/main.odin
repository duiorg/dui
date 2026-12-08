package rows

import "core:fmt"
import "libs:dui"

FILES :: [?]string {
	"Notes.txt",
	"Budget.xlsx",
	"Photos",
	"Archive.zip",
	"Readme.md",
	"Logo.png",
	"Draft.doc",
	"Music",
}
LAYERS :: [?]string{"Circle 1", "Rectangle 1", "Text 1"}

Row_Drag :: struct {
	name: [32]u8,
}

File :: struct {
	name: string,
	key:  u64,
}

Deleted :: struct {
	at:   int,
	file: File,
}

State :: struct {
	files:  [dynamic]File,
	cards:  [dynamic]string,
	picked: dui.Selection,
	undo:   [dynamic]Deleted,
	late:   bool,
	status: string,
	buf:    [160]u8,
	layer:  int,
	hidden: [len(LAYERS)]bool,
}

row_drag :: proc(name: string) -> Row_Drag {
	payload: Row_Drag
	copy(payload.name[:], name)
	return payload
}

row_name :: proc(payload: ^Row_Drag) -> string {
	name_len := 0
	for name_len < len(payload.name) && payload.name[name_len] != 0 {
		name_len += 1
	}
	return string(payload.name[:name_len])
}

set_status :: proc(state: ^State, format: string, args: ..any) {
	state.status = fmt.bprintf(state.buf[:], format, ..args)
}

first_picked :: proc(state: ^State) -> string {
	for file in state.files {
		if dui.selection_has(&state.picked, file.key) {
			return file.name
		}
	}
	return ""
}

delete_picked :: proc(state: ^State) {
	clear(&state.undo)
	for file_idx := len(state.files) - 1; file_idx >= 0; file_idx -= 1 {
		file := state.files[file_idx]
		if dui.selection_has(&state.picked, file.key) {
			inject_at(&state.undo, 0, Deleted{at = file_idx, file = file})
			ordered_remove(&state.files, file_idx)
		}
	}
}

undo_delete :: proc(state: ^State) {
	if len(state.undo) == 0 do return

	dui.selection_clear(&state.picked)
	for deleted in state.undo {
		inject_at(&state.files, deleted.at, deleted.file)
		dui.selection_add(&state.picked, deleted.file.key)
	}
	clear(&state.undo)
}

dropped :: proc(ui: ^dui.UI, state: ^State, name, into: string) {
	is_file := false
	picked := false
	for file in state.files {
		if file.name == name {
			is_file = true
			picked = dui.selection_has(&state.picked, file.key)
		}
	}
	verb := "Dropped"
	if dui.drag_copy(ui) do verb = "Copied"

	if is_file && picked && len(state.picked.keys) > 1 {
		set_status(state, "%s %d items into %s", verb, len(state.picked.keys), into)
	} else {
		set_status(state, "%s %s into %s", verb, name, into)
	}
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.key_pressed(ui, .Z) {
		state.late = !state.late
	}
	if dui.key_pressed(ui, .X) && len(state.files) > 0 {
		ordered_remove(&state.files, 0)
	}
	if dui.shortcut(ui, {dui.primary_mod(ui)}, .Z) {
		undo_delete(state)
	}

	if payload, _, missed := dui.drag_missed(ui, Row_Drag); missed {
		set_status(state, "Missed %s", row_name(&payload))
	}

	if dui.row(ui, {padding = dui.all(24), gap = 24, width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {gap = 12, width = dui.fixed(300)}) {
			dui.heading(ui, "Files")
			picked := &state.picked
			if dui.listbox_multi(
				ui,
				picked,
				{label = "Files", height = dui.fixed(300), deletable = true, finder = true},
			) {
				for file in state.files {
					row := dui.option(ui, file.name, {key = file.key})
					if row.double_clicked {
						set_status(state, "Double %s", file.name)
					}
					dui.drag_source(ui, row_drag(file.name))
					if dui.context_menu(ui) {
						if dui.menu_item(ui, "Open") {
							set_status(state, "Opened %s", file.name)
						}
						if dui.menu_item(ui, "Rename") {
							set_status(state, "Renaming %s", file.name)
						}
						if dui.menu_item(ui, "Delete") {
							set_status(state, "Deleting %s", file.name)
						}
					}
				}
			}
			if dui.context_menu(ui) {
				if dui.menu_item(ui, "New file") do set_status(state, "New file")
				if dui.menu_item(ui, "Select all") do set_status(state, "List select all")
				if dui.menu_item(ui, "Refresh") do set_status(state, "List refresh")
			}
			if picked.changed && len(picked.keys) == 1 {
				set_status(state, "Selected %s", first_picked(state))
			}
			if picked.open {
				set_status(state, "Opened %s", first_picked(state))
			}
			if picked.delete {
				delete_picked(state)
			}
			if dui.box(
				ui,
				{
					label = "Empty area",
					role = .Group,
					block_pointer = true,
					width = dui.fixed(300),
					height = dui.fixed(120),
					border = dui.rgb(0xd4d4d8),
					border_width = 1,
					radius = 8,
				},
			) {}
			if state.late {
				if payload, ok := dui.drop_target(ui, Row_Drag); ok {
					dropped(ui, state, row_name(&payload), "Empty area")
				}
			}
			if dui.context_menu(ui) {
				if dui.menu_item(ui, "New file") {
					set_status(state, "New file")
				}
				if dui.menu_item(ui, "Paste") {
					set_status(state, "Paste")
				}
			}
		}
		if dui.column(ui, {gap = 12, width = dui.fixed(260)}) {
			dui.heading(ui, "Drop")
			if dui.box(
				ui,
				{
					label = "Folder",
					role = .Group,
					block_pointer = true,
					width = dui.fixed(240),
					height = dui.fixed(120),
					border = dui.rgb(0xd4d4d8),
					border_width = 1,
					radius = 8,
				},
			) {}
			if payload, ok := dui.drop_target(ui, Row_Drag); ok {
				dropped(ui, state, row_name(&payload), "Folder")
			}
			dui.heading(ui, "Cards")
			for card in state.cards {
				dui.scope(ui, card)
				if dui.box(
					ui,
					{
						dir = .Row,
						gap = 8,
						align = .Center,
						padding = dui.all(10),
						width = dui.fixed(240),
						radius = 6,
						border = dui.rgb(0xd4d4d8),
						border_width = 1,
						cursor = .Grab,
						role = .Group,
						label = card,
					},
				) {
					dui.text(ui, card)
					if dui.button(ui, "Star").clicked {
						set_status(state, "Starred %s", card)
					}
				}
				dui.drag_source(ui, row_drag(card))
			}
			dui.text(ui, state.status)

			dui.heading(ui, "Layers")
			if dui.listbox(ui, &state.layer, {label = "Layers", width = dui.fixed(240)}) {
				for name, layer_idx in LAYERS {
					dui.scope(ui, name)
					if _, ok := dui.option_row(ui, name); ok {
						dui.icon(ui, .Grip, 14)
						dui.text(ui, name, {width = dui.grow()})
						hide_verb := "Hide"
						toggle_icon: dui.Icon = .Minus
						if state.hidden[layer_idx] {
							hide_verb = "Show"
							toggle_icon = .Plus
						}
						hide := fmt.tprintf("%s %s", hide_verb, name)
						if dui.icon_button(ui, toggle_icon, hide).clicked {
							state.hidden[layer_idx] = !state.hidden[layer_idx]
						}
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	state.layer = -1
	state.status = "Ready"
	for name, i in FILES {
		append(&state.files, File{name = name, key = u64(i + 1)})
	}
	append(&state.cards, "Alpha", "Beta")
	dui.run({title = "Rows", size = {720, 720}}, app, &state)
}
