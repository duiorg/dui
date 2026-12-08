package sevenguis

import "core:fmt"
import "core:strconv"
import "core:strings"
import "libs:dui"

ROWS :: 100
COLS :: 26

Cell :: struct {
	formula: string,
	value:   f64,
	shown:   string,
	numeric: bool,
	visit:   enum u8 {
		Stale,
		Busy,
		Done,
	},
}

Cells :: struct {
	grid:     [ROWS][COLS]Cell,
	selected: [2]int,
	editing:  bool,
	focused:  bool,
	reveal:   bool,
	draft:    strings.Builder,
}

cells :: proc(ui: ^dui.UI, cells_state: ^Cells) {
	scroll_box := dui.Box {
		width        = dui.grow(),
		height       = dui.grow(),
		border       = BORDER,
		border_width = 1,
		focusable    = true,
		role         = .Group,
		label        = "Spreadsheet",
	}
	if dui.scroll(ui, scroll_box, horizontal = true) {
		sheet := dui.here(ui)
		if sheet.focused && !cells_state.editing {
			sheet_keys(ui, cells_state)
		}

		if dui.column(ui, {gap = 1, fill = BORDER}) {
			if dui.row(ui, {gap = 1}) {
				header(ui, "", 40, COLS)
				for column in 0 ..< COLS {
					header(ui, fmt.tprintf("%c", 'A' + column), 90, u64(column))
				}
			}

			for row in 0 ..< ROWS {
				if dui.row(ui, {gap = 1, key = u64(row)}) {
					header(ui, fmt.tprint(row), 40)
					for column in 0 ..< COLS {
						cell(ui, cells_state, sheet.id, row, column)
					}
				}
			}
		}
	}
}

header :: proc(ui: ^dui.UI, label: string, width: f32, key: u64 = 0) {
	box := dui.Box {
		width   = dui.fixed(width),
		height  = dui.fixed(30),
		fill    = MUTED,
		align   = .Center,
		justify = .Center,
		key     = key,
	}
	if dui.box(ui, box) {
		dui.text(ui, label, {color = MUTED_FG, key = key})
	}
}

cell :: proc(ui: ^dui.UI, cells_state: ^Cells, sheet: dui.Id, row, column: int) {
	selected := cells_state.selected == {row, column}

	border := dui.Color{}
	border_width: f32 = 0
	if selected {
		border = RING
		border_width = 2
	}

	box := dui.Box {
		width        = dui.fixed(90),
		height       = dui.fixed(30),
		fill         = BG,
		border       = border,
		border_width = border_width,
		padding      = {6, 0, 6, 0},
		align        = .Center,
		clip         = true,
		clickable    = true,
		role         = .Group,
		label        = fmt.tprintf("%c%d", 'A' + column, row),
		key          = u64(column),
	}
	if dui.row(ui, box) {
		result := dui.here(ui)
		if result.pressed && !selected {
			if cells_state.editing do commit(cells_state)
			cells_state.selected = {row, column}
		}
		if result.pressed && !cells_state.editing {
			dui.focus(ui, sheet)
		}
		if result.double_clicked do start_edit(cells_state)
		if selected && cells_state.reveal {
			ui.reveal = result.id
			cells_state.reveal = false
		}

		if selected && cells_state.editing {
			cancel := dui.key_pressed(ui, .Escape)
			field := dui.field(
				ui,
				&cells_state.draft,
				{label = box.label, width = dui.grow(), borderless = true, autofocus = true},
			)
			if field.focused do cells_state.focused = true

			if cancel || field.submitted || cells_state.focused && !field.focused {
				if !cancel do commit(cells_state)
				cells_state.editing = false
				dui.focus(ui, sheet)
			}
		} else {
			dui.text(ui, cells_state.grid[row][column].shown, {nowrap = true})
		}
	}
}

sheet_keys :: proc(ui: ^dui.UI, cells_state: ^Cells) {
	moves := [?]struct {
		key:  dui.Key,
		step: [2]int,
	}{{.Up, {-1, 0}}, {.Down, {1, 0}}, {.Left, {0, -1}}, {.Right, {0, 1}}}

	for move in moves {
		if dui.key_pressed(ui, move.key) {
			cells_state.selected = {
				clamp(cells_state.selected.x + move.step.x, 0, ROWS - 1),
				clamp(cells_state.selected.y + move.step.y, 0, COLS - 1),
			}
			cells_state.reveal = true
		}
	}

	if dui.key_pressed(ui, .Enter) do start_edit(cells_state)

	if dui.key_pressed(ui, .Backspace) || dui.key_pressed(ui, .Delete) {
		strings.builder_reset(&cells_state.draft)
		commit(cells_state)
	}
}

start_edit :: proc(cells_state: ^Cells) {
	strings.builder_reset(&cells_state.draft)
	strings.write_string(
		&cells_state.draft,
		cells_state.grid[cells_state.selected.x][cells_state.selected.y].formula,
	)

	cells_state.editing = true
	cells_state.focused = false
}

commit :: proc(cells_state: ^Cells) {
	cell := &cells_state.grid[cells_state.selected.x][cells_state.selected.y]
	delete(cell.formula)

	cell.formula = strings.clone(strings.to_string(cells_state.draft))
	cells_state.editing = false

	recalculate(cells_state)
}

recalculate :: proc(cells_state: ^Cells) {
	for &row in cells_state.grid {
		for &cell in row do cell.visit = .Stale
	}

	for row in 0 ..< ROWS {
		for column in 0 ..< COLS {
			evaluate(cells_state, row, column)
		}
	}
}

evaluate :: proc(cells_state: ^Cells, row, column: int) -> (f64, bool) {
	cell := &cells_state.grid[row][column]
	switch cell.visit {
	case .Busy:
		return 0, false
	case .Done:
		return cell.value, cell.numeric
	case .Stale:
	}

	cell.visit = .Busy
	delete(cell.shown)

	if strings.has_prefix(cell.formula, "=") {
		parser := Parser {
			s   = cells_state,
			src = cell.formula[1:],
			ok  = true,
		}
		cell.value = expr(&parser)
		skip_space(&parser)

		cell.numeric = parser.ok && parser.pos == len(parser.src)
		if cell.numeric {
			cell.shown = fmt.aprintf("%.10g", cell.value)
		} else {
			cell.shown = strings.clone("#ERROR")
		}
	} else {
		cell.value, cell.numeric = strconv.parse_f64(cell.formula)
		cell.numeric ||= len(cell.formula) == 0
		cell.shown = strings.clone(cell.formula)
	}

	cell.visit = .Done
	return cell.value, cell.numeric
}

Parser :: struct {
	s:   ^Cells,
	src: string,
	pos: int,
	ok:  bool,
}

skip_space :: proc(parser: ^Parser) {
	for parser.pos < len(parser.src) && parser.src[parser.pos] == ' ' {
		parser.pos += 1
	}
}

eat :: proc(parser: ^Parser, ch: u8) -> bool {
	skip_space(parser)
	if parser.pos < len(parser.src) && parser.src[parser.pos] == ch {
		parser.pos += 1
		return true
	}

	return false
}

expr :: proc(parser: ^Parser) -> f64 {
	value := term(parser)
	for {
		if eat(parser, '+') {
			value += term(parser)
		} else if eat(parser, '-') {
			value -= term(parser)
		} else {
			return value
		}
	}
}

term :: proc(parser: ^Parser) -> f64 {
	value := factor(parser)
	for {
		if eat(parser, '*') {
			value *= factor(parser)
		} else if eat(parser, '/') {
			value /= factor(parser)
		} else {
			return value
		}
	}
}

factor :: proc(parser: ^Parser) -> f64 {
	if eat(parser, '-') do return -factor(parser)

	if eat(parser, '(') {
		value := expr(parser)
		parser.ok &&= eat(parser, ')')
		return value
	}

	start := parser.pos
	for parser.pos < len(parser.src) &&
	    (is_alpha(parser.src[parser.pos]) ||
			    is_digit(parser.src[parser.pos]) ||
			    parser.src[parser.pos] == '.') {
		parser.pos += 1
	}
	word := parser.src[start:parser.pos]

	if ref, ok := parse_ref(word); ok {
		return range_values(parser, ref, ref)[0]
	}

	if eat(parser, '(') {
		return call(parser, strings.to_lower(word, context.temp_allocator))
	}

	value, ok := strconv.parse_f64(word)
	parser.ok &&= ok

	return value
}

call :: proc(parser: ^Parser, name: string) -> f64 {
	args := make([dynamic]f64, context.temp_allocator)
	for !eat(parser, ')') {
		if len(args) > 0 && !eat(parser, ',') {
			parser.ok = false
			return 0
		}

		append(&args, ..range_or_expr(parser))
	}

	if len(args) == 0 do return 0

	total := 0.0
	lo := args[0]
	hi := args[0]
	product := 1.0
	for arg in args {
		total += arg
		product *= arg
		lo = min(lo, arg)
		hi = max(hi, arg)
	}

	switch name {
	case "sum":
		return total
	case "avg":
		return total / f64(len(args))
	case "min":
		return lo
	case "max":
		return hi
	case "prod":
		return product
	}

	parser.ok = false
	return 0
}

range_or_expr :: proc(parser: ^Parser) -> []f64 {
	skip_space(parser)

	start := parser.pos
	for parser.pos < len(parser.src) &&
	    (is_alpha(parser.src[parser.pos]) ||
			    is_digit(parser.src[parser.pos]) ||
			    parser.src[parser.pos] == ':') {
		parser.pos += 1
	}

	from_text, _, to_text := strings.partition(parser.src[start:parser.pos], ":")
	from, from_ok := parse_ref(from_text)
	to, to_ok := parse_ref(to_text)
	if from_ok && to_ok do return range_values(parser, from, to)

	parser.pos = start
	return slice_of(expr(parser))
}

slice_of :: proc(value: f64) -> []f64 {
	out := make([]f64, 1, context.temp_allocator)
	out[0] = value

	return out
}

range_values :: proc(parser: ^Parser, from, to: [2]int) -> []f64 {
	out := make([dynamic]f64, context.temp_allocator)
	for row in min(from.x, to.x) ..= max(from.x, to.x) {
		for column in min(from.y, to.y) ..= max(from.y, to.y) {
			value, ok := evaluate(parser.s, row, column)
			parser.ok &&= ok
			append(&out, value)
		}
	}

	return out[:]
}

parse_ref :: proc(word: string) -> ([2]int, bool) {
	if len(word) < 2 || !is_alpha(word[0]) do return {}, false

	for ch in word[1:] {
		if !is_digit(u8(ch)) do return {}, false
	}

	row, ok := strconv.parse_int(word[1:], 10)
	return {row, int(word[0] | 0x20 - 'a')}, ok && row < ROWS
}

is_alpha :: proc(ch: u8) -> bool {
	return ch | 0x20 >= 'a' && ch | 0x20 <= 'z'
}

is_digit :: proc(ch: u8) -> bool {
	return ch >= '0' && ch <= '9'
}
