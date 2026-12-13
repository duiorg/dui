package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:testing"
import "core:time"

Item_Drag :: struct {
	from: int,
}

D_App :: struct {
	items: [dynamic]string,
	drops: int,
}

d_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^D_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 6, width = dui.fixed(300)}) {
		for item, item_idx in state.items {
			dui.scope(ui, item)
			over := dui.drag_over(ui, dui.id(ui, "row"), Item_Drag)

			row_fill := LIGHT_MUTED
			if over {
				row_fill = LIGHT_HOVER
			}

			if dui.box(
				ui,
				{
					key = 1,
					width = dui.grow(),
					padding = dui.all(8),
					fill = row_fill,
					role = .Group,
					label = item,
				},
			) {
				dui.text(ui, item)
			}

			dui.drag_source(ui, Item_Drag{item_idx})
			if dropped, ok := dui.drop_target(ui, Item_Drag); ok {
				moved := state.items[dropped.from]
				ordered_remove(&state.items, dropped.from)
				inject_at(&state.items, item_idx, moved)
				state.drops += 1
			}
		}
	}
}

@(test)
drag_and_drop_reorders :: proc(t: ^testing.T) {
	state: D_App
	append(&state.items, "one", "two", "three", "four")
	defer delete(state.items)

	harness: dt.Harness
	dt.start(&harness, d_app, &state)
	defer dt.stop(&harness)

	one := dt.find(&harness, .Group, "one")
	three := dt.find(&harness, .Group, "three")
	dt.h_press_drag(
		&harness,
		dt.center(one),
		dt.center(three),
		proc(harness: ^dt.Harness) -> bool {
			_, ok := dui.dragging(&harness.ui, Item_Drag)
			return ok
		},
	)
	testing.expect(t, harness.ui.drag.active == false, "drag finished")
	testing.expect_value(t, state.drops, 1)
	testing.expect_value(t, state.items[0], "two")
	testing.expect_value(t, state.items[2], "one")

	four := dt.find(&harness, .Group, "four")
	dt.drag(&harness, dt.center(four), {700, 500})
	testing.expect_value(t, state.drops, 1)

	two := dt.find(&harness, .Group, "two")
	two_center := dt.center(two)
	dt.move(&harness, two_center)
	dt.press(&harness, two_center)
	dt.move(&harness, two_center + {0, 60})
	testing.expect(t, harness.ui.drag.active, "dragging")

	command_count := len(harness.out.commands)
	dt.key(&harness, .Escape)
	testing.expect(t, !harness.ui.drag.active, "escape cancels")
	testing.expect(t, len(harness.out.commands) < command_count, "preview removed")

	dt.move(&harness, two_center + {0, 80})
	testing.expect(t, !harness.ui.drag.active, "stays cancelled while held")
	dt.release(&harness, two_center + {0, 60})
	testing.expect_value(t, state.drops, 1)

	four = dt.find(&harness, .Group, "four")
	two = dt.find(&harness, .Group, "two")
	dt.drag(&harness, dt.center(four), dt.center(two))
	testing.expect_value(t, state.drops, 2)
	testing.expect_value(t, state.items[0], "four")
}

Lay_App :: struct {
	ids: [8]dui.Id,
}

lay_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Lay_App)(data)
	if dui.column(ui, {width = dui.grow(), height = dui.grow(), padding = dui.all(10), gap = 10}) {
		if dui.row(ui, {width = dui.grow(), gap = 10, height = dui.fixed(40)}) {
			_ = dui.leaf(ui, {width = dui.fixed(100), height = dui.grow()})
			state.ids[0] = ui.last_id
			_ = dui.leaf(ui, {width = dui.grow(1)})
			state.ids[1] = ui.last_id
			_ = dui.leaf(ui, {width = dui.grow(3)})
			state.ids[2] = ui.last_id
		}

		if dui.grid(ui, {width = dui.fixed(640), gap = 10, row_gap = 10, fill_min = 150}) {
			for cell_idx in 0 ..< 6 {
				dui.scope(ui, cell_idx)

				span := 1
				if cell_idx == 0 {
					span = 2
				}
				_ = dui.leaf(ui, {height = dui.fixed(30), span = span})

				if cell_idx < 2 {
					state.ids[3 + cell_idx] = ui.last_id
				}
			}
		}

		if dui.row(
			ui,
			{width = dui.fixed(200), justify = .Between, align = .Center, height = dui.fixed(50)},
		) {
			_ = dui.leaf(ui, {width = dui.fixed(20), height = dui.fixed(20)})
			_ = dui.leaf(ui, {width = dui.fixed(20), height = dui.fixed(10)})
			state.ids[5] = ui.last_id
		}

		dui.text(ui, "the quick brown fox jumps over the lazy dog", {width = dui.fixed(120)})
		state.ids[6] = ui.last_id
	}
}

@(test)
layout_flex_grid_text :: proc(t: ^testing.T) {
	state: Lay_App
	harness: dt.Harness
	dt.start(&harness, lay_app, &state)
	defer dt.stop(&harness)

	rect_of :: proc(harness: ^dt.Harness, id: dui.Id) -> dui.Rect {
		return dui.rect_of(&harness.ui, id)
	}

	fixed_leaf := rect_of(&harness, state.ids[0])
	testing.expect_value(t, fixed_leaf, dui.Rect{10, 10, 100, 40})

	free_width := f32(780 - 100 - 20)
	grow_one := rect_of(&harness, state.ids[1])
	grow_three := rect_of(&harness, state.ids[2])
	testing.expect_value(t, grow_one.w, free_width / 4)
	testing.expect_value(t, grow_three.w, free_width * 3 / 4)
	testing.expect_value(t, grow_three.x + grow_three.w, 790)

	first_cell := rect_of(&harness, state.ids[3])
	second_cell := rect_of(&harness, state.ids[4])
	column_width := (640 - 30) / f32(4)
	testing.expect_value(t, first_cell.w, column_width * 2 + 10)
	testing.expect_value(t, second_cell.x, first_cell.x + first_cell.w + 10)
	testing.expect_value(t, second_cell.y, first_cell.y)

	justified := rect_of(&harness, state.ids[5])
	testing.expect_value(t, justified.x, 10 + 200 - 20)
	testing.expect_value(t, justified.y - fixed_leaf.y, 40 + 10 + 30 + 10 + 30 + 10 + 20)

	wrapped_text := rect_of(&harness, state.ids[6])
	line_height := f32(20)
	testing.expect_value(t, wrapped_text.w, 120)
	testing.expect(
		t,
		wrapped_text.h >= line_height * 4,
		fmt.tprint("wrapped text height", wrapped_text.h),
	)
}

@(test)
grid_spans_wrap_at_track_boundaries :: proc(t: ^testing.T) {
	ui: dui.UI
	dui.ui_init(&ui, {})
	defer dui.ui_destroy(&ui)

	columns := []dui.Size{dui.fixed(20), dui.fixed(30), dui.fixed(40)}
	ids: [4]dui.Id
	dui.frame_begin(&ui, {400, 300}, 0)
	if dui.grid(&ui, {columns = columns, gap = 2, row_gap = 3}) {
		for span, i in ([4]int{2, 2, 1, 1}) {
			_ = dui.leaf(&ui, {span = span, width = dui.fixed(10), height = dui.fixed(10)})
			ids[i] = ui.last_id
		}
	}
	dui.frame_end(&ui)

	testing.expect_value(t, dui.rect_of(&ui, ids[0]), dui.Rect{0, 0, 10, 10})
	testing.expect_value(t, dui.rect_of(&ui, ids[1]), dui.Rect{0, 13, 10, 10})
	testing.expect_value(t, dui.rect_of(&ui, ids[2]), dui.Rect{54, 13, 10, 10})
	testing.expect_value(t, dui.rect_of(&ui, ids[3]), dui.Rect{0, 26, 10, 10})
}

Idle_App :: struct {
	frames:    int,
	on:        bool,
	row_count: int,
}

idle_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Idle_App)(data)
	state.frames += 1
	if dui.column(ui, {padding = dui.all(10), gap = 4}) {
		dui.checkbox(ui, "Toggle", &state.on)
		for row_idx in 0 ..< state.row_count {
			dui.scope(ui, row_idx)
			if dui.row(ui, {gap = 8, padding = dui.all(4), fill = LIGHT_MUTED, radius = 4}) {
				dui.text(ui, "Item label that is reasonably long")
				dui.button(ui, "Edit", {size = .Small})
			}
		}
	}
}

@(test)
idle_is_quiet :: proc(t: ^testing.T) {
	state: Idle_App
	state.row_count = 5
	harness: dt.Harness
	dt.start(&harness, idle_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, harness.out.wake_at, 0)
	testing.expect(t, !harness.out.rerun, "settled")

	dt.advance(&harness, 0.1)
	testing.expect(t, !harness.out.changed, "no repaint needed without input")
	testing.expect(t, !dui.has_input(&harness.ui), "no pending input")

	runs_before := harness.runs
	dt.click_on(&harness, .Checkbox, "Toggle")
	click_runs := harness.runs - runs_before
	testing.expect(t, click_runs <= 8, fmt.tprint("bounded reruns", click_runs))
	testing.expect_value(t, harness.out.wake_at, 0)
}

@(test)
ids_are_stable_and_unique :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
			ids := (^[dynamic]dui.Id)(data)
			clear(ids)
			for _ in 0 ..< 3 {
				dui.button(ui, "Same")
				append(ids, ui.last_id)
			}
			for key in 0 ..< 3 {
				dui.scope(ui, key)
				dui.button(ui, "Keyed")
				append(ids, ui.last_id)
			}
		}, nil)
	defer dt.stop(&harness)

	ids: [dynamic]dui.Id
	defer delete(ids)
	harness.data = &ids
	dt.frame(&harness)

	first := make([]dui.Id, len(ids))
	defer delete(first)
	copy(first, ids[:])

	dt.frame(&harness)
	for id, id_idx in ids {
		testing.expect_value(t, id, first[id_idx])
	}

	for id_idx in 0 ..< len(ids) {
		for other_idx in id_idx + 1 ..< len(ids) {
			testing.expect(t, ids[id_idx] != ids[other_idx], "unique")
		}
	}
}

@(test)
perf_big_ui :: proc(t: ^testing.T) {
	state: Idle_App
	state.row_count = 1000
	harness: dt.Harness
	dt.start(&harness, idle_app, &state)
	defer dt.stop(&harness)

	node_count := len(harness.ui.nodes)
	FRAME_COUNT :: 50

	stopwatch: time.Stopwatch
	time.stopwatch_start(&stopwatch)
	for _ in 0 ..< FRAME_COUNT {
		harness.time += 0.016
		dui.frame_begin(&harness.ui, harness.size, harness.time)
		idle_app(&harness.ui, &state)
		_ = dui.frame_end(&harness.ui)
	}
	time.stopwatch_stop(&stopwatch)

	per_frame_us := time.duration_microseconds(time.stopwatch_duration(stopwatch)) / FRAME_COUNT
	fmt.printfln("perf: %d nodes, %.0f µs per frame", node_count, per_frame_us)
	testing.expect(t, node_count > 4000, "big tree")
	testing.expect(t, per_frame_us < 16000, "under a frame")
}

Count_App :: struct {
	clicks: int,
}

count_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Count_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 8}) {
		if dui.button(ui, "Add").clicked {
			state.clicks += 1
		}
		dui.text(ui, fmt.tprintf("Clicked %d times", state.clicks))
	}
}

@(test)
click_without_move_reports_change :: proc(t: ^testing.T) {
	state: Count_App
	harness: dt.Harness
	dt.start(&harness, count_app, &state)
	defer dt.stop(&harness)

	button_center := dt.center(dt.find(&harness, .Button, "Add"))
	dt.move(&harness, button_center)
	for expected_clicks in 1 ..= 3 {
		dt.press(&harness, button_center)
		dt.release(&harness, button_center)
		testing.expect_value(t, state.clicks, expected_clicks)
		testing.expect(
			t,
			harness.out.changed,
			"the pass the host paints from must report the click",
		)
	}

	dt.tick(&harness)
	dt.frame(&harness)
	testing.expect(t, !harness.out.changed)
}

LIGHT_BG :: dui.Color{0xff, 0xff, 0xff, 0xff}
LIGHT_MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 0xff}
LIGHT_HOVER :: dui.Color{0, 0, 0, 12}
LIGHT_BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 0xff}
