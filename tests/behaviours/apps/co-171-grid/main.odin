package co_171_grid

import "core:fmt"
import "core:strings"
import "libs:dui"

ROWS :: 30

State :: struct {
	values: [ROWS][3]string,
	sheet:  dui.Table_State,
	tree:   dui.Table_State,
}

COLUMNS := [?]dui.Column {
	{label = "Name", width = 100, sortable = true},
	{label = "Size", width = 100, sortable = true},
	{label = "Kind", width = 100, sortable = true},
}

TREE_COLUMNS := [?]dui.Column{{label = "Item", width = 140}, {label = "Detail", width = 120}}

TREE_KEYS := [?]u64{1, 2}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.row(ui, {padding = dui.all(24), gap = 24, width = dui.grow(), height = dui.grow()}) {
		keys := make([]u64, ROWS, context.temp_allocator)
		for row in 0 ..< ROWS {
			keys[row] = u64(row + 1)
		}
		options := dui.Table {
			label       = "Sheet",
			width       = dui.fixed(342),
			height      = dui.fixed(600),
			keys        = keys,
			mode        = .Cells,
			multi       = true,
			row_numbers = true,
			editable    = true,
		}
		if dui.table(ui, &state.sheet, COLUMNS[:], options) {
			for row in dui.table_rows(ui) {
				if dui.table_row(ui, row, {label = fmt.tprintf("Row %d", row + 1)}) {
					for column in dui.table_columns(ui) {
						label := fmt.tprintf("%c%d", 'A' + column, row + 1)
						if dui.table_cell(
							ui,
							column,
							state.values[row][column],
							{label = label},
						) {}
					}
				}
			}
		}
		if edit := state.sheet.edit; edit.row != 0 {
			edit_row_idx := edit.row - 1
			state.values[edit_row_idx][edit.column] = strings.clone(edit.text)
		}

		if dui.column(ui, {gap = 16, width = dui.grow()}) {
			dui.button(ui, "After grid")
			tree_options := dui.Table {
				label  = "Tree",
				width  = dui.fixed(262),
				height = dui.fixed(120),
				keys   = TREE_KEYS[:],
				mode   = .Cells,
				tree   = true,
			}
			open := dui.table_expanded(&state.tree, 1)
			if !open {
				tree_options.keys = TREE_KEYS[:1]
			}
			if dui.table(ui, &state.tree, TREE_COLUMNS[:], tree_options) {
				for row in dui.table_rows(ui) {
					name := "Child"
					if row == 0 do name = "Parent"

					if dui.table_row(
						ui,
						row,
						{label = name, level = i32(row + 1), branch = row == 0},
					) {
						for column in dui.table_columns(ui) {
							text := name
							if column != 0 {
								text = fmt.tprintf("%s 2", name)
							}
							if dui.table_cell(ui, column, text) {}
						}
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	kinds := [?]string{"Folder", "Document", "Image"}
	for row in 0 ..< ROWS {
		state.values[row] = {
			fmt.aprintf("Item %d", row + 1),
			fmt.aprintf("%d KB", row * 7 + 3),
			kinds[row % 3],
		}
	}
	dui.run({title = "Grid", size = {720, 680}}, app, &state)
}
