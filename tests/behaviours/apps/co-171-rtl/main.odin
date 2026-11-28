package co_171_rtl

import "core:fmt"
import "libs:dui"

ROWS :: 6

State :: struct {
	sheet: dui.Table_State,
}

COLUMNS := [?]dui.Column {
	{label = "Pinned", width = 90, pinned = true},
	{label = "Name", width = 120},
	{label = "Size", width = 120},
	{label = "Kind", width = 120},
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 16, width = dui.grow(), height = dui.grow()}) {
		keys := make([]u64, ROWS, context.temp_allocator)
		for row in 0 ..< ROWS {
			keys[row] = u64(row + 1)
		}

		options := dui.Table {
			label  = "Files",
			width  = dui.fixed(320),
			height = dui.fixed(240),
			keys   = keys,
			mode   = .Cells,
		}

		if dui.table(ui, &state.sheet, COLUMNS[:], options) {
			for row in dui.table_rows(ui) {
				if dui.table_row(ui, row, {label = fmt.tprintf("Row %d", row + 1)}) {
					for column in dui.table_columns(ui) {
						label := fmt.tprintf("%c%d", 'A' + column, row + 1)
						if dui.table_cell(ui, column, label, {label = label}) {}
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	dui.run({title = "RTL table", size = {480, 360}}, app, &state)
}
