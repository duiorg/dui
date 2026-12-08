package co_086_table

import "core:fmt"
import "libs:dui"

State :: struct {
	files: dui.Table_State,
	last:  string,
}

COLUMNS := [?]dui.Column {
	{label = "Name", width = 120},
	{label = "Size", width = 90},
	{label = "Date", width = 110},
}
KEYS := [?]u64{1, 2, 3}
FILES := [3][3]string {
	{"Budget.xlsx", "24 KB", "Mar 3"},
	{"Photos", "1.2 GB", "Feb 9"},
	{"Music", "3.4 GB", "Jan 2"},
}

app :: proc(ui: ^dui.UI, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 12, width = dui.grow(), height = dui.grow()}) {
		options := dui.Table {
			label  = "Files",
			width  = dui.fixed(340),
			height = dui.fixed(160),
			keys   = KEYS[:],
			mode   = .Cells,
			multi  = true,
		}
		if dui.table(ui, &state.files, COLUMNS[:], options) {
			for row in dui.table_rows(ui) {
				file_name := FILES[row][0]
				if dui.table_row(ui, row, {label = file_name}) {
					for column in dui.table_columns(ui) {
						label := fmt.tprintf("%s %s", file_name, COLUMNS[column].label)
						if dui.table_cell(ui, column, FILES[row][column], {label = label}) {}
						if dui.context_menu(ui, {key = u64(row * len(COLUMNS) + column + 1)}) {
							if dui.menu_item(ui, fmt.tprintf("Cell %s", label)) {
								state.last = label
							}
						}
					}
				}
			}
		}
		dui.text(ui, fmt.tprintf("Last: %s", state.last))
	}
}

main :: proc() {
	state: State
	dui.run({title = "Table cells", size = {520, 360}}, app, &state)
}
