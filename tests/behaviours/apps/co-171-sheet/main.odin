package co_171_sheet

import "core:fmt"
import "libs:dui"

ROWS :: 60
COLUMNS :: 40

State :: struct {
	sheet:   dui.Table_State,
	columns: [COLUMNS]dui.Column,
}

letters :: proc(column: int) -> string {
	if column < 26 {
		return fmt.tprintf("%c", 'A' + column)
	}
	return fmt.tprintf("%c%c", 'A' + column / 26 - 1, 'A' + column % 26)
}

app :: proc(ui: ^dui.Context, state: ^State) {
	if dui.column(ui, {padding = dui.all(24), gap = 8}) {
		keys := make([]u64, ROWS, context.temp_allocator)
		for row in 0 ..< ROWS {
			keys[row] = u64(row + 1)
		}

		options := dui.Table {
			label       = "Sheet",
			width       = dui.fixed(342),
			height      = dui.fixed(400),
			keys        = keys,
			mode        = .Cells,
			multi       = true,
			row_numbers = true,
		}

		if dui.table(ui, &state.sheet, state.columns[:], options) {
			for row in dui.table_rows(ui) {
				if dui.table_row(ui, row, {label = fmt.tprintf("Row %d", row + 1)}) {
					for column in dui.table_columns(ui) {
						label := fmt.tprintf("%s%d", letters(column), row + 1)
						if dui.table_cell(ui, column, fmt.tprint(row * column), {label = label}) {}
					}
				}
			}
		}
	}
}

main :: proc() {
	state: State
	for &column, i in state.columns {
		column = {
			label = fmt.aprintf("Col %d", i + 1),
			width = 40,
		}
	}

	dui.run({title = "Sheet", size = {420, 500}}, app, &state)
}
