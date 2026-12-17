package vopr

import dui "../../dui"
import "core:fmt"
import "core:slice"
import "core:strconv"
import "core:strings"

// A file table in pages, sorted by a column header and with rows selected by click, under a
// breadcrumb of folders. Buttons add, take out and move rows; a server renames, resizes, adds and
// takes out rows and sorts by two columns. The rows shown are the app's, in the order its headers
// say, the page its pager says, selected as it holds.
TABLE := Scenario {
	name = "table",
	size = {620, 460},
	steps = 100,
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 2,
		.Click = 10,
		.Key = 5,
		.Wheel = 1,
		.Resize = 2,
		.Blur = 1,
		.A11y_Press = 3,
		.App = 3,
	},
	keys = {
		.Tab,
		.Enter,
		.Space,
		.Escape,
		.Up,
		.Down,
		.Home,
		.End,
		.Page_Up,
		.Page_Down,
		.Left,
		.Right,
	},
	app = sheet_app,
	create = proc(config: Config) -> rawptr {
		state := new(Sheet_State)
		state.path = make([dynamic]string)
		append(&state.path, "Home", "Projects")
		for _ in 0 ..< 11 do sheet_add(state, len(state.rows))
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		return new(Sheet_Model)
	},
	generate = sheet_generate,
	predict = sheet_predict,
	apply = proc(run: ^Run, world: ^World, action: Action) {
		sheet_change((^Sheet_State)(world.state), action.value)
	},
	check = sheet_check,
	minimums = {
		{"sorts clicked", 40},
		{"rows clicked", 66},
		{"pages turned", 11},
		{"crumbs used", 11},
		{"two-column sorts shown", 160},
	},
}

SHEET_PAGE :: 6
SHEET_MAX :: 30
SHEET_NAMES := []string {
	"alpha",
	"bravo",
	"charlie",
	"delta",
	"echo",
	"foxtrot",
	"golf",
	"hotel",
	"india",
	"juliet",
	"kilo",
	"lima",
}
SHEET_KINDS := []string{"doc", "image", "code", "audio"}
SHEET_FOLDERS := []string{"dui", "tests", "vopr", "saved", "build", "deps", "examples"}
SHEET_COLUMNS := []dui.Column {
	{label = "Name", width = 140, sortable = true},
	{label = "Size", width = 80, sortable = true},
	{label = "Kind", width = 90, sortable = true},
}

Sheet_Row :: struct {
	key:  u64,
	name: string,
	size: int,
	kind: int,
}

Sheet_State :: struct {
	rows:     [dynamic]Sheet_Row,
	table:    dui.Table_State,
	page:     int,
	path:     [dynamic]string,
	next_key: u64,
}

// What the last step should show, as far as it says.
Sheet_Model :: struct {
	header: string,
	sort:   dui.Sort_Dir,
	row:    string,
	page:   int,
	crumbs: int,
	open:   bool,
}

sheet_add :: proc(state: ^Sheet_State, at: int) {
	state.next_key += 1
	key := state.next_key
	name := fmt.aprintf("%s %d", SHEET_NAMES[key % u64(len(SHEET_NAMES))], key)
	row := Sheet_Row{key, name, int(key * 37 % 50), int(key % u64(len(SHEET_KINDS)))}
	inject_at(&state.rows, clamp(at, 0, len(state.rows)), row)
}

sheet_less :: proc(a, b: Sheet_Row, sorts: []dui.Table_Sort) -> bool {
	for sort in sorts {
		order := 0
		switch sort.column {
		case 0:
			order = strings.compare(a.name, b.name)
		case 1:
			order = a.size - b.size
		case 2:
			order = strings.compare(SHEET_KINDS[a.kind], SHEET_KINDS[b.kind])
		}
		if sort.descending do order = -order
		if order != 0 do return order < 0
	}
	return false
}

// The rows in the order shown: sorted by the headers, otherwise as the app keeps them.
sheet_sorted :: proc(state: ^Sheet_State) -> []Sheet_Row {
	rows := slice.clone(state.rows[:], context.temp_allocator)
	// Insertion sort keeps rows that tie in the app's order.
	for i in 1 ..< len(rows) {
		for j := i; j > 0 && sheet_less(rows[j], rows[j - 1], state.table.sort[:]); j -= 1 {
			rows[j], rows[j - 1] = rows[j - 1], rows[j]
		}
	}
	return rows
}

sheet_pages :: proc(state: ^Sheet_State) -> int {
	return max(1, (len(state.rows) + SHEET_PAGE - 1) / SHEET_PAGE)
}

sheet_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Sheet_State)(data)
	state.page = clamp(state.page, 0, sheet_pages(state) - 1)
	sorted := sheet_sorted(state)
	first := state.page * SHEET_PAGE
	shown := sorted[first:min(first + SHEET_PAGE, len(sorted))]
	keys := make([]u64, len(shown), context.temp_allocator)
	for row, i in shown do keys[i] = row.key

	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		if used := dui.breadcrumb(ui, state.path[:]); used >= 0 {
			resize(&state.path, used + 1)
		}
		if dui.row(ui, {gap = 6, align = .Center, wrap = true, row_gap = 4, width = dui.grow()}) {
			if dui.button(ui, "Open", {size = .Small}).clicked && len(state.path) < 8 {
				append(&state.path, SHEET_FOLDERS[len(state.path) % len(SHEET_FOLDERS)])
			}
			if dui.button(ui, "Add", {size = .Small}).clicked && len(state.rows) < SHEET_MAX {
				sheet_add(state, len(state.rows))
			}
			if dui.button(ui, "Remove", {size = .Small, disabled = len(state.table.selected) == 0}).clicked {
				for i := len(state.rows) - 1; i >= 0; i -= 1 {
					if slice.contains(state.table.selected[:], state.rows[i].key) do ordered_remove(&state.rows, i)
				}
				clear(&state.table.selected)
			}
			if dui.button(ui, "Move up", {size = .Small}).clicked do sheet_move(state, -1)
			if dui.button(ui, "Move down", {size = .Small}).clicked do sheet_move(state, 1)
		}

		options := dui.Table {
			label  = "Files",
			width  = dui.grow(),
			height = dui.fixed(232),
			keys   = keys,
			multi  = true,
		}
		if dui.table(ui, &state.table, SHEET_COLUMNS, options) {
			for row_idx in dui.table_rows(ui) {
				row := shown[row_idx]
				if dui.table_row(ui, row_idx, {label = row.name}) {
					for column in dui.table_columns(ui) {
						text := row.name
						if column == 1 do text = fmt.tprintf("%d KB", row.size)
						if column == 2 do text = SHEET_KINDS[row.kind]
						if dui.table_cell(ui, column, text) {}
					}
				}
			}
		}

		if dui.row(ui, {gap = 8, align = .Center}) {
			if dui.button(ui, "Previous", {size = .Small, disabled = state.page == 0}).clicked {
				state.page -= 1
			}
			dui.text(ui, fmt.tprintf("Page %d of %d", state.page + 1, sheet_pages(state)))
			if dui.button(ui, "Next", {size = .Small, disabled = state.page >= sheet_pages(state) - 1}).clicked {
				state.page += 1
			}
		}
	}
}

// Moves the selected row a place in the app's own order.
sheet_move :: proc(state: ^Sheet_State, by: int) {
	if len(state.table.selected) != 1 do return

	for row, i in state.rows {
		if row.key != state.table.selected[0] do continue

		to := i + by
		if to < 0 || to >= len(state.rows) do return
		state.rows[i], state.rows[to] = state.rows[to], state.rows[i]
		return
	}
}

sheet_change :: proc(state: ^Sheet_State, value: int) {
	pick := value / 16
	switch value % 16 {
	case 0, 1, 2:
		if len(state.rows) < SHEET_MAX do sheet_add(state, pick % (len(state.rows) + 1))
	case 3, 4:
		if len(state.rows) == 0 do break
		removed := state.rows[pick % len(state.rows)]
		ordered_remove(&state.rows, pick % len(state.rows))
		for key, i in state.table.selected {
			if key == removed.key {
				ordered_remove(&state.table.selected, i)
				break
			}
		}
	case 5, 6:
		if len(state.rows) == 0 do break
		state.rows[pick % len(state.rows)].size = pick / 7 % 50
	case 7:
		if len(state.rows) == 0 do break
		row := &state.rows[pick % len(state.rows)]
		row.name = fmt.aprintf("%s %d", SHEET_NAMES[pick / 3 % len(SHEET_NAMES)], row.key)
	case 8, 9:
		clear(&state.table.sort)
		append(
			&state.table.sort,
			dui.Table_Sort{2, pick % 2 == 0},
			dui.Table_Sort{1, pick / 2 % 2 == 0},
		)
	case 10:
		clear(&state.table.sort)
	case 11:
		state.page = pick % sheet_pages(state)
	case 12:
		if len(state.path) < 8 do append(&state.path, SHEET_FOLDERS[pick % len(SHEET_FOLDERS)])
	case 13:
		if len(state.path) > 1 do pop(&state.path)
	case 14, 15:
		if len(state.rows) < 2 do break
		from := pick % len(state.rows)
		row := state.rows[from]
		ordered_remove(&state.rows, from)
		inject_at(&state.rows, pick / 5 % (len(state.rows) + 1), row)
	}
}

sheet_generate :: proc(run: ^Run) -> (Action, bool) {
	if run.down do return {}, false

	rng := &run.rng
	if rng_chance(rng, 12) do return {kind = .App, value = rng_below(rng, 1 << 20)}, true
	if rng_chance(rng, 20) {
		role := rng_pick(rng, []dui.Role{.Column_Header, .Row, .Row, .Button, .Link})
		node, ok := target_pick(run, role)
		if ok do return aimed_at(run, .Click, node), true
	}
	return {}, false
}

sheet_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^Sheet_Model)(run.model)
	model^ = {
		page   = -1,
		crumbs = -1,
	}
	world := fast(run)
	if popup_open(world) || !effect.has_click do return

	clicked := effect.clicks
	#partial switch clicked.role {
	case .Column_Header:
		// A header clicked with the mouse may start a move instead, and one scrolled to a sliver is
		// all resize handle, which the accessibility tree leaves out.
		if action.kind == .Press || action.kind == .Release do return
		if clicked.rect.w < 24 && action.kind == .Click do return

		model.header = strings.clone(clicked.label)
		model.sort = .Ascending
		sorted := 0
		for header in nodes_inside(world, .Table, "Files", .Column_Header) {
			if header.place.sort != .None do sorted += 1
		}
		// A header out of view is not built, but a sorted one shows its place when there are more.
		alone := sorted == 1 && clicked.value == ""
		if alone && clicked.place.sort == .Ascending do model.sort = .Descending
		count(run, "sorts clicked")
	case .Row:
		if action.kind != .Click do return
		model.row = strings.clone(clicked.label)
		count(run, "rows clicked")
	case .Button:
		page, pages := sheet_page_shown(world)
		switch clicked.label {
		case "Next":
			model.page = min(page + 1, pages)
			count(run, "pages turned")
		case "Previous":
			model.page = max(page - 1, 1)
			count(run, "pages turned")
		case "Open":
			model.open = true
		}
	case .Link:
		crumbs := nodes_inside(world, .Navigation, "Breadcrumb", .Link)
		for crumb, i in crumbs {
			if crumb.id == clicked.id do model.crumbs = i + 1
		}
		count(run, "crumbs used")
	}
}

// The page the pager shows, and of how many.
sheet_page_shown :: proc(world: ^World) -> (int, int) {
	for node in world.harness.out.a11y {
		if !strings.has_prefix(node.label, "Page ") do continue

		words := strings.fields(node.label, context.temp_allocator)
		if len(words) != 4 do continue
		page, _ := strconv.parse_int(words[1])
		pages, _ := strconv.parse_int(words[3])
		return page, pages
	}
	return 0, 0
}

// The sort the check orders by, which a sort proc can't take as an argument.
@(thread_local)
sheet_sorting: []dui.Table_Sort

sheet_check :: proc(run: ^Run, world: ^World) {
	state := (^Sheet_State)(world.state)
	model := (^Sheet_Model)(run.model)
	headers := nodes_inside(world, .Table, "Files", .Column_Header)

	CLICKED :: "a click does what it says"
	if model.header != "" {
		for header in headers {
			wanted := dui.Sort_Dir.None
			if header.label == model.header do wanted = model.sort
			check(
				run,
				header.place.sort == wanted,
				CLICKED,
				"%q sorts %v, not %v",
				header.label,
				header.place.sort,
				wanted,
			)
		}
	}
	if model.row != "" {
		for row in nodes_inside(world, .Table, "Files", .Row) {
			if row.place.row <= 1 do continue
			selected := .Selected in row.states
			check(
				run,
				selected == (row.label == model.row),
				CLICKED,
				"row %q selected %v after %q",
				row.label,
				selected,
				model.row,
			)
		}
	}
	page, pages := sheet_page_shown(world)
	if model.page > 0 {
		check(run, page == model.page, CLICKED, "page %d, not %d", page, model.page)
	}
	if model.crumbs > 0 {
		check(
			run,
			len(state.path) == model.crumbs,
			CLICKED,
			"%d folders deep, not %d",
			len(state.path),
			model.crumbs,
		)
	}
	if run.failed do return

	SHOWN :: "the table shows the app's rows"
	check(
		run,
		page == state.page + 1 && pages == sheet_pages(state),
		SHOWN,
		"page %d of %d",
		page,
		pages,
	)

	// Each header shows its place in the sort, and the rows follow it.
	for header in headers {
		column := -1
		for spec, i in SHEET_COLUMNS {
			if spec.label == header.label do column = i
		}
		wanted := dui.Sort_Dir.None
		priority := 0
		for sort, i in state.table.sort {
			if sort.column != column do continue
			wanted = .Ascending
			if sort.descending do wanted = .Descending
			priority = i + 1
		}
		check(
			run,
			header.place.sort == wanted,
			SHOWN,
			"%q sorts %v, not %v",
			header.label,
			header.place.sort,
			wanted,
		)
		if len(state.table.sort) > 1 && priority > 0 {
			shown := fmt.tprint(priority)
			check(
				run,
				header.value == shown,
				SHOWN,
				"%q is sort %q, not %q",
				header.label,
				header.value,
				shown,
			)
			if !world.slow do count(run, "two-column sorts shown")
		}
	}
	if run.failed do return

	rows := slice.clone(state.rows[:], context.temp_allocator)
	sheet_sorting = state.table.sort[:]
	slice.stable_sort_by(rows, proc(a, b: Sheet_Row) -> bool {
		return sheet_less(a, b, sheet_sorting)
	})
	first := state.page * SHEET_PAGE
	header_rows := i32(1)
	for row in nodes_inside(world, .Table, "Files", .Row) {
		// The header row.
		if !node_shown(row) || row.place.row <= header_rows do continue

		at := first + int(row.place.row - header_rows) - 1
		check(
			run,
			at >= first && at < min(first + SHEET_PAGE, len(rows)),
			SHOWN,
			"row %q at %d",
			row.label,
			at,
		)
		if run.failed do return

		wanted := rows[at]
		check(
			run,
			row.label == wanted.name,
			SHOWN,
			"row %d is %q, not %q",
			at,
			row.label,
			wanted.name,
		)
		selected := slice.contains(state.table.selected[:], wanted.key)
		check(
			run,
			(.Selected in row.states) == selected,
			SHOWN,
			"row %q selected %v",
			row.label,
			row.states,
		)
		if run.failed do return
	}

	// The breadcrumb ends on the folder the app is in.
	crumb_end, ok := node_find(world, .Static_Text, state.path[len(state.path) - 1])
	if ok do check(run, crumb_end.current == .Page, SHOWN, "the last crumb %q is not current", crumb_end.label)
}
