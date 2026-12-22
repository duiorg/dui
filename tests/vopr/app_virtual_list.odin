package vopr

import dui "../../dui"
import "core:fmt"
import "core:strings"

// A long list of rows of many heights, built a screenful at a time, while rows come, go and grow.
VIRTUAL_LIST := Scenario {
	name = "virtual_list",
	size = {420, 400},
	weights = #partial{
		.Wait = 2,
		.Move = 2,
		.Press = 3,
		.Click = 6,
		.Key = 3,
		.Wheel = 8,
		.Resize = 2,
		.Blur = 1,
		.Cancel = 1,
		.A11y_Press = 2,
		.App = 6,
	},
	keys = {.Tab, .Tab, .Enter, .Space, .Up, .Down, .Home, .End, .Page_Up, .Page_Down},
	slack = PIXEL,
	measures = true,
	app = list_app,
	create = proc(config: Config) -> rawptr {
		state := new(List_State)
		list_fill(state, config)
		return state
	},
	model = proc(run: ^Run) -> rawptr {
		model := new(List_State)
		list_fill(model, run.config)
		return model
	},
	predict = list_predict,
	// Narrower, the text of a row wraps past it.
	allow = proc(run: ^Run, action: Action, effect: Effect) -> bool {
		return action.kind != .Resize || action.by.x >= 280
	},
	apply = proc(run: ^Run, world: ^World, action: Action) {
		list_change((^List_State)(world.state), action.value)
	},
	sync = list_sync,
	check = list_check,
	minimums = {
		{"opens", 48},
		{"adds", 18},
		{"removes", 18},
		{"resizes", 5},
		{"reveals", 16},
		{"lists past one view", 643},
	},
}

LIST_GAP :: 6

List_Row :: struct {
	id:     int,
	height: int,
	opens:  int,
}

List_State :: struct {
	rows:    [dynamic]List_Row,
	next_id: int,
	// The row to bring into view, or -1.
	reveal:  int,
	align:   dui.Rows_Align,
	changed: string,
}

list_fill :: proc(state: ^List_State, config: Config) {
	rng := Rng{config.seed}
	row_count := rng_pick(&rng, []int{0, 1, 5, 200, 200, 500})
	for _ in 0 ..< row_count {
		state.next_id += 1
		append(&state.rows, List_Row{id = state.next_id, height = list_height(state.next_id)})
	}
	state.reveal = -1
}

// Most rows are short, some taller than the window.
list_height :: proc(number: int) -> int {
	if number % 29 == 7 do return 500
	return 28 + (number * 7919) % 5 * 17
}

list_change :: proc(state: ^List_State, value: int) {
	row_count := len(state.rows)
	at := value / 8 % max(row_count, 1)
	switch value % 8 {
	case 0, 1:
		state.next_id += 1
		row := List_Row {
			id     = state.next_id,
			height = list_height(value / 8),
		}
		inject_at(&state.rows, min(at, row_count), row)
		state.changed = "adds"
	case 2, 3:
		if row_count == 0 do break

		ordered_remove(&state.rows, at)
		state.changed = "removes"
	case 4:
		if row_count == 0 do break

		state.rows[at].height = list_height(value / 64)
		state.changed = "resizes"
	case 5 ..< 8:
		if row_count == 0 do break

		state.reveal = at
		state.align = dui.Rows_Align(value / 8192 % len(dui.Rows_Align))
		state.changed = "reveals"
	}
}

list_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^List_State)(data)
	list_id: dui.Id
	if dui.column(ui, {padding = dui.all(10), gap = 8, width = dui.grow(), height = dui.grow()}) {
		to := -1
		if dui.row(ui, {gap = 8}) {
			if dui.button(ui, "Top").clicked do to = 0
			if dui.button(ui, "Bottom").clicked do to = len(state.rows) - 1
		}
		row_keys := make([]u64, len(state.rows), context.temp_allocator)
		for row, i in state.rows do row_keys[i] = u64(row.id)
		options := dui.Rows {
			row_keys = row_keys,
			gap      = LIST_GAP,
			estimate = 40,
			role     = .Scroll_Area,
			label    = "Rows",
		}
		if list, ok := dui.rows(ui, len(state.rows), options); ok {
			list_id = list.id
			for row_idx in dui.rows_next(ui, &list) {
				list_row(ui, &state.rows[row_idx])
			}
		}
		if to >= 0 do dui.rows_reveal(ui, list_id, to)
		if state.reveal >= 0 {
			dui.rows_reveal(ui, list_id, state.reveal, state.align)
			state.reveal = -1
		}
	}
}

list_row :: proc(ui: ^dui.UI, row: ^List_Row) {
	box := dui.Box {
		key     = u64(row.id),
		width   = dui.grow(),
		height  = dui.fixed(f32(row.height)),
		gap     = 8,
		padding = {8, 0, 8, 0},
		align   = .Center,
		fill    = {240, 240, 245, 255},
		role    = .Group,
		label   = fmt.tprintf("Row %d", row.id),
	}
	if row.id % 3 == 0 {
		// Replayed from memory for as long as what it shows is the same.
		box.dir = .Row
		version := dui.mix(u64(row.opens), u64(row.height))
		if dui.memo(ui, version, box) do list_row_content(ui, row)
	} else if dui.row(ui, box) {
		list_row_content(ui, row)
	}
}

list_row_content :: proc(ui: ^dui.UI, row: ^List_Row) {
	dui.text(ui, fmt.tprintf("%d opened %d times", row.id, row.opens))
	if dui.button(ui, fmt.tprintf("Open %d", row.id)).clicked do row.opens += 1
}

list_predict :: proc(run: ^Run, action: Action, effect: Effect) {
	model := (^List_State)(run.model)
	model.changed = ""
	if action.kind == .App {
		list_change(model, action.value)
		if model.changed != "" do count(run, model.changed)
	}
	if !effect.has_click do return

	for &row in model.rows {
		if effect.clicks.label == fmt.tprintf("Open %d", row.id) {
			row.opens += 1
			count(run, "opens")
		}
	}
	if len(model.rows) == 0 do return

	if effect.clicks.label == "Top" {
		model.reveal = 0
		model.changed = "reveals"
	}
	if effect.clicks.label == "Bottom" {
		model.reveal = len(model.rows) - 1
		model.changed = "reveals"
	}
}

list_check :: proc(run: ^Run, world: ^World) {
	model := (^List_State)(run.model)
	state := (^List_State)(world.state)
	RULE :: "rows match the model"
	check(
		run,
		len(state.rows) == len(model.rows),
		RULE,
		"%d, not %d",
		len(state.rows),
		len(model.rows),
	)
	if run.failed do return

	for row, i in state.rows {
		check(run, row == model.rows[i], RULE, "row %d is %v, not %v", i, row, model.rows[i])
	}
	list_check_screen(run, world, model)
}

// Where the row taller than the window starts, if one shows.
list_tall_at :: proc(world: ^World) -> f32 {
	for command in world.harness.out.commands {
		if command.kind == .Rect && command.rect.h >= world.harness.size.y do return command.rect.y
	}
	return 0
}

// How far a scroll goes depends on the heights a list knows so far, which the two copies learn in
// another order. When they end up in different places, both go on from the same row.
list_sync :: proc(run: ^Run) {
	// Texts too, as a row taller than the view shows the same wherever it is.
	texts :: proc(world: ^World) -> (list: dui.Id, texts: []dui.A11y_Node) {
		found := make([dynamic]dui.A11y_Node, context.temp_allocator)
		for node in world.harness.out.a11y {
			if node.role == .Scroll_Area do list = node.id
			if node.role != .Static_Text && node.role != .Group && node.role != .Button do continue
			if node_shown(node) && node.label != "" && min(node.rect.w, node.rect.h) > PIXEL * 2 {
				append(&found, node)
			}
		}
		return list, found[:]
	}
	list, fast_texts := texts(fast(run))
	_, slow_texts := texts(slow(run))
	same := len(fast_texts) == len(slow_texts)
	first := ""
	for text, i in fast_texts {
		if text.role == .Group && first == "" do first = strings.clone(text.label, context.temp_allocator)
		if same do same = rects_near(text.rect, slow_texts[i].rect, PIXEL)
	}
	if same do same = near(list_tall_at(fast(run)), list_tall_at(slow(run)), PIXEL)
	if same || first == "" do return

	count(run, "lists brought together")
	model := (^List_State)(run.model)
	for row, i in model.rows {
		if fmt.tprintf("Row %d", row.id) != first do continue

		for &world in run.worlds {
			dui.rows_reveal(&world.harness.ui, list, i, .Start)
			world_frame(run, &world)
		}
		break
	}
	model.changed = ""
}

// The rows on screen are the model's, one after the other, and leave no hole in the view.
list_check_screen :: proc(run: ^Run, world: ^World, model: ^List_State) {
	view, has_view := node_find(world, .Scroll_Area, "Rows")
	if !has_view do return

	FILLS :: "rows fill the view"
	previous := -1
	bottom := view.rect.y
	shown_reveal := model.changed != "reveals" || run.last.kind == .Wait
	for node in world.harness.out.a11y {
		if node.role != .Group || node.label == "" || !node_shown(node) do continue

		id: int
		for c in node.label[len("Row "):] do id = id * 10 + int(c - '0')
		row_idx := previous + 1
		if previous < 0 {
			for row, i in model.rows {
				if row.id == id do row_idx = i
			}
		}
		check(run, row_idx < len(model.rows), FILLS, "%q is past the last row", node.label)
		if run.failed do return

		row := model.rows[row_idx]
		check(run, row.id == id, FILLS, "%q shows where row %d goes", node.label, row.id)
		if previous < 0 {
			at_top := row_idx == 0 || node.rect.y <= view.rect.y + LIST_GAP + 1
			check(
				run,
				at_top,
				FILLS,
				"the first on screen, %q, starts at %v",
				node.label,
				node.rect.y,
			)
		} else {
			check(
				run,
				near(node.rect.y, bottom + LIST_GAP, PIXEL),
				FILLS,
				"%q starts at %v, and the one before ends at %v",
				node.label,
				node.rect.y,
				bottom,
			)
		}
		cut_above := node.rect.y <= view.rect.y + 0.6
		cut_below := node.rect.y + node.rect.h >= view.rect.y + view.rect.h - 0.6
		if cut_above || cut_below {
			check(
				run,
				node.rect.h <= f32(row.height) + PIXEL,
				FILLS,
				"%q is %v high",
				node.label,
				node.rect.h,
			)
		} else {
			check(
				run,
				near(node.rect.h, f32(row.height), PIXEL),
				FILLS,
				"%q is %v high",
				node.label,
				node.rect.h,
			)
		}
		if model.reveal == row_idx {
			shown_reveal = true
			whole :=
				near(node.rect.h, f32(row.height), PIXEL) || near(node.rect.h, view.rect.h, PIXEL)
			if model.changed == "reveals" && run.last.kind != .Wait {
				check(
					run,
					whole,
					"a revealed row shows whole",
					"%q shows %v of %d",
					node.label,
					node.rect.h,
					row.height,
				)
			}
		}
		previous = row_idx
		bottom = node.rect.y + node.rect.h
		if run.failed do return
	}
	if len(model.rows) == 0 do return

	view_end := view.rect.y + view.rect.h
	if view.rect.h > LIST_GAP {
		to_the_end := previous == len(model.rows) - 1 || bottom >= view_end - LIST_GAP - 1
		check(run, to_the_end, FILLS, "they end at %v, and the view at %v", bottom, view_end)
		check(
			run,
			shown_reveal,
			"a revealed row shows whole",
			"row %d is not on screen",
			model.reveal,
		)
	}
	if previous >= 0 && bottom >= view_end do count(run, "lists past one view")
}
