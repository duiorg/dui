package sevenguis

import doui "../../doui"
import "core:fmt"
import "core:strconv"
import "core:strings"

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

cells :: proc(ui: ^doui.Context, s: ^Cells) {
	scroll_box := doui.Box {
		width        = doui.grow(),
		height       = doui.grow(),
		border       = ui.theme.border,
		border_width = 1,
		focusable    = true,
		role         = .Group,
		label        = "Spreadsheet",
	}
	if doui.scroll(ui, scroll_box, horizontal = true) {
		sheet := doui.here(ui)
		if sheet.focused && !s.editing do sheet_keys(ui, s)
		if doui.column(ui, {gap = 1, fill = ui.theme.border}) {
			if doui.row(ui, {gap = 1}) {
				header(ui, "", 40, COLS)
				for c in 0 ..< COLS do header(ui, fmt.tprintf("%c", 'A' + c), 90, u64(c))
			}
			for r in 0 ..< ROWS {
				if doui.row(ui, {gap = 1, key = u64(r)}) {
					header(ui, fmt.tprint(r), 40)
					for c in 0 ..< COLS do cell(ui, s, sheet.id, r, c)
				}
			}
		}
	}
}

header :: proc(ui: ^doui.Context, label: string, width: f32, key: u64 = 0) {
	box := doui.Box {
		width   = doui.fixed(width),
		height  = doui.fixed(30),
		fill    = ui.theme.muted,
		align   = .Center,
		justify = .Center,
		key     = key,
	}
	if doui.box(ui, box) do doui.text(ui, label, {color = ui.theme.muted_fg, key = key})
}

cell :: proc(ui: ^doui.Context, s: ^Cells, sheet: doui.Id, r, c: int) {
	selected := s.selected == {r, c}
	box := doui.Box {
		width        = doui.fixed(90),
		height       = doui.fixed(30),
		fill         = ui.theme.bg,
		border       = selected ? ui.theme.ring : {},
		border_width = selected ? 2 : 0,
		padding      = {6, 0, 6, 0},
		align        = .Center,
		clip         = true,
		clickable    = true,
		role         = .Group,
		label        = fmt.tprintf("%c%d", 'A' + c, r),
		key          = u64(c),
	}
	if doui.row(ui, box) {
		result := doui.here(ui)
		if result.pressed && !selected {
			if s.editing do commit(s)
			s.selected = {r, c}
		}
		if result.pressed && !s.editing do doui.focus(ui, sheet)
		if result.double_clicked do start_edit(s)
		if selected && s.reveal {
			doui.reveal(ui, result.id)
			s.reveal = false
		}

		if selected && s.editing {
			cancel := doui.key_pressed(ui, .Escape)
			field := doui.field(
				ui,
				&s.draft,
				{label = box.label, width = doui.grow(), borderless = true, autofocus = true},
			)
			if field.focused do s.focused = true
			if cancel || field.submitted || s.focused && !field.focused {
				if !cancel do commit(s)
				s.editing = false
				doui.focus(ui, sheet)
			}
		} else {
			doui.text(ui, s.grid[r][c].shown, {nowrap = true})
		}
	}
}

sheet_keys :: proc(ui: ^doui.Context, s: ^Cells) {
	moves := [?]struct {
		key:  doui.Key,
		step: [2]int,
	}{{.Up, {-1, 0}}, {.Down, {1, 0}}, {.Left, {0, -1}}, {.Right, {0, 1}}}
	for move in moves {
		if doui.key_pressed(ui, move.key) {
			s.selected = {
				clamp(s.selected.x + move.step.x, 0, ROWS - 1),
				clamp(s.selected.y + move.step.y, 0, COLS - 1),
			}
			s.reveal = true
		}
	}
	if doui.key_pressed(ui, .Enter) do start_edit(s)
	if doui.key_pressed(ui, .Backspace) || doui.key_pressed(ui, .Delete) {
		strings.builder_reset(&s.draft)
		commit(s)
	}
}

start_edit :: proc(s: ^Cells) {
	strings.builder_reset(&s.draft)
	strings.write_string(&s.draft, s.grid[s.selected.x][s.selected.y].formula)
	s.editing, s.focused = true, false
}

commit :: proc(s: ^Cells) {
	cell := &s.grid[s.selected.x][s.selected.y]
	delete(cell.formula)
	cell.formula = strings.clone(strings.to_string(s.draft))
	s.editing = false
	recalculate(s)
}

recalculate :: proc(s: ^Cells) {
	for &row in s.grid do for &cell in row do cell.visit = .Stale
	for r in 0 ..< ROWS do for c in 0 ..< COLS do evaluate(s, r, c)
}

evaluate :: proc(s: ^Cells, r, c: int) -> (f64, bool) {
	cell := &s.grid[r][c]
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
		p := Parser {
			s   = s,
			src = cell.formula[1:],
			ok  = true,
		}
		cell.value = expr(&p)
		skip_space(&p)
		cell.numeric = p.ok && p.pos == len(p.src)
		cell.shown = cell.numeric ? fmt.aprintf("%.10g", cell.value) : strings.clone("#ERROR")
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

skip_space :: proc(p: ^Parser) {
	for p.pos < len(p.src) && p.src[p.pos] == ' ' do p.pos += 1
}

eat :: proc(p: ^Parser, ch: u8) -> bool {
	skip_space(p)
	if p.pos < len(p.src) && p.src[p.pos] == ch {
		p.pos += 1
		return true
	}
	return false
}

expr :: proc(p: ^Parser) -> f64 {
	value := term(p)
	for {
		if eat(p, '+') do value += term(p)
		else if eat(p, '-') do value -= term(p)
		else do return value
	}
}

term :: proc(p: ^Parser) -> f64 {
	value := factor(p)
	for {
		if eat(p, '*') do value *= factor(p)
		else if eat(p, '/') do value /= factor(p)
		else do return value
	}
}

factor :: proc(p: ^Parser) -> f64 {
	if eat(p, '-') do return -factor(p)
	if eat(p, '(') {
		value := expr(p)
		p.ok &&= eat(p, ')')
		return value
	}
	start := p.pos
	for p.pos < len(p.src) && (is_alpha(p.src[p.pos]) || is_digit(p.src[p.pos]) || p.src[p.pos] == '.') do p.pos += 1
	word := p.src[start:p.pos]
	if ref, ok := parse_ref(word); ok do return range_values(p, ref, ref)[0]
	if eat(p, '(') do return call(p, strings.to_lower(word, context.temp_allocator))
	value, ok := strconv.parse_f64(word)
	p.ok &&= ok
	return value
}

call :: proc(p: ^Parser, name: string) -> f64 {
	args := make([dynamic]f64, context.temp_allocator)
	for !eat(p, ')') {
		if len(args) > 0 && !eat(p, ',') {
			p.ok = false
			return 0
		}
		append(&args, ..range_or_expr(p))
	}
	if len(args) == 0 do return 0
	total, lo, hi := 0.0, args[0], args[0]
	product := 1.0
	for v in args {
		total += v
		product *= v
		lo, hi = min(lo, v), max(hi, v)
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
	p.ok = false
	return 0
}

range_or_expr :: proc(p: ^Parser) -> []f64 {
	skip_space(p)
	start := p.pos
	for p.pos < len(p.src) && (is_alpha(p.src[p.pos]) || is_digit(p.src[p.pos]) || p.src[p.pos] == ':') do p.pos += 1
	from_text, _, to_text := strings.partition(p.src[start:p.pos], ":")
	from, from_ok := parse_ref(from_text)
	to, to_ok := parse_ref(to_text)
	if from_ok && to_ok do return range_values(p, from, to)
	p.pos = start
	return slice_of(expr(p))
}

slice_of :: proc(value: f64) -> []f64 {
	out := make([]f64, 1, context.temp_allocator)
	out[0] = value
	return out
}

range_values :: proc(p: ^Parser, from, to: [2]int) -> []f64 {
	out := make([dynamic]f64, context.temp_allocator)
	for r in min(from.x, to.x) ..= max(from.x, to.x) {
		for c in min(from.y, to.y) ..= max(from.y, to.y) {
			value, ok := evaluate(p.s, r, c)
			p.ok &&= ok
			append(&out, value)
		}
	}
	return out[:]
}

parse_ref :: proc(word: string) -> ([2]int, bool) {
	if len(word) < 2 || !is_alpha(word[0]) do return {}, false
	for ch in word[1:] do if !is_digit(u8(ch)) do return {}, false
	row, ok := strconv.parse_int(word[1:], 10)
	return {row, int(word[0] | 0x20 - 'a')}, ok && row < ROWS
}

is_alpha :: proc(ch: u8) -> bool {
	return ch | 0x20 >= 'a' && ch | 0x20 <= 'z'
}

is_digit :: proc(ch: u8) -> bool {
	return ch >= '0' && ch <= '9'
}
