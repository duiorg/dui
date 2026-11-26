package doui_tests

import doui "../doui"
import dt "../doui/testing"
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

d_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^D_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 6, width = doui.fixed(300)}) {
		for item, item_idx in state.items {
			doui.scope(ui, item)
			over := doui.drag_over(ui, doui.id(ui, "row"), Item_Drag)

			row_fill := LIGHT_MUTED
			if over {
				row_fill = LIGHT_HOVER
			}

			if doui.box(
				ui,
				{key = 1, width = doui.grow(), padding = doui.all(8), fill = row_fill, role = .Group, label = item},
			) {
				doui.text(ui, item)
			}

			doui.drag_source(ui, Item_Drag{item_idx})
			if dropped, ok := doui.drop_target(ui, Item_Drag); ok {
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
	dt.h_press_drag(&harness, dt.center(one), dt.center(three), proc(harness: ^dt.Harness) -> bool {
		_, ok := doui.dragging(&harness.ui, Item_Drag)
		return ok
	})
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
	ids: [8]doui.Id,
}

lay_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Lay_App)(data)
	if doui.column(ui, {width = doui.grow(), height = doui.grow(), padding = doui.all(10), gap = 10}) {
		if doui.row(ui, {width = doui.grow(), gap = 10, height = doui.fixed(40)}) {
			_ = doui.leaf(ui, {width = doui.fixed(100), height = doui.grow()})
			state.ids[0] = ui.last_id
			_ = doui.leaf(ui, {width = doui.grow(1)})
			state.ids[1] = ui.last_id
			_ = doui.leaf(ui, {width = doui.grow(3)})
			state.ids[2] = ui.last_id
		}

		if doui.grid(ui, {width = doui.fixed(640), gap = 10, row_gap = 10, fill_min = 150}) {
			for cell_idx in 0 ..< 6 {
				doui.scope(ui, cell_idx)

				span := 1
				if cell_idx == 0 {
					span = 2
				}
				_ = doui.leaf(ui, {height = doui.fixed(30), span = span})

				if cell_idx < 2 {
					state.ids[3 + cell_idx] = ui.last_id
				}
			}
		}

		if doui.row(ui, {width = doui.fixed(200), justify = .Between, align = .Center, height = doui.fixed(50)}) {
			_ = doui.leaf(ui, {width = doui.fixed(20), height = doui.fixed(20)})
			_ = doui.leaf(ui, {width = doui.fixed(20), height = doui.fixed(10)})
			state.ids[5] = ui.last_id
		}

		doui.text(ui, "the quick brown fox jumps over the lazy dog", {width = doui.fixed(120)})
		state.ids[6] = ui.last_id
	}
}

@(test)
layout_flex_grid_text :: proc(t: ^testing.T) {
	state: Lay_App
	harness: dt.Harness
	dt.start(&harness, lay_app, &state)
	defer dt.stop(&harness)

	rect_of :: proc(harness: ^dt.Harness, id: doui.Id) -> doui.Rect {
		return doui.rect_of(&harness.ui, id)
	}

	fixed_leaf := rect_of(&harness, state.ids[0])
	testing.expect_value(t, fixed_leaf, doui.Rect{10, 10, 100, 40})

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
	testing.expect(t, wrapped_text.h >= line_height * 4, fmt.tprint("wrapped text height", wrapped_text.h))
}

Idle_App :: struct {
	frames:    int,
	on:        bool,
	row_count: int,
}

idle_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Idle_App)(data)
	state.frames += 1
	if doui.column(ui, {padding = doui.all(10), gap = 4}) {
		doui.checkbox(ui, "Toggle", &state.on)
		for row_idx in 0 ..< state.row_count {
			doui.scope(ui, row_idx)
			if doui.row(ui, {gap = 8, padding = doui.all(4), fill = LIGHT_MUTED, radius = 4}) {
				doui.text(ui, "Item label that is reasonably long")
				doui.button(ui, "Edit", {size = .Small})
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
	testing.expect(t, !doui.has_input(&harness.ui), "no pending input")

	runs_before := harness.runs
	dt.click_on(&harness, .Checkbox, "Toggle")
	click_runs := harness.runs - runs_before
	testing.expect(t, click_runs <= 8, fmt.tprint("bounded reruns", click_runs))
	testing.expect_value(t, harness.out.wake_at, 0)
}

@(test)
ids_are_stable_and_unique :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^doui.Context, data: rawptr) {
			ids := (^[dynamic]doui.Id)(data)
			clear(ids)
			for _ in 0 ..< 3 {
				doui.button(ui, "Same")
				append(ids, ui.last_id)
			}
			for key in 0 ..< 3 {
				doui.scope(ui, key)
				doui.button(ui, "Keyed")
				append(ids, ui.last_id)
			}
		}, nil)
	defer dt.stop(&harness)

	ids: [dynamic]doui.Id
	defer delete(ids)
	harness.data = &ids
	dt.frame(&harness)

	first := make([]doui.Id, len(ids))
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
		doui.frame_begin(&harness.ui, harness.size, harness.time)
		idle_app(&harness.ui, &state)
		_ = doui.frame_end(&harness.ui)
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

count_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Count_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 8}) {
		if doui.button(ui, "Add").clicked {
			state.clicks += 1
		}
		doui.text(ui, fmt.tprintf("Clicked %d times", state.clicks))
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
		testing.expect(t, harness.out.changed, "the pass the host paints from must report the click")
	}

	dt.tick(&harness)
	dt.frame(&harness)
	testing.expect(t, !harness.out.changed)
}

LIGHT_BG :: doui.Color{0xff, 0xff, 0xff, 0xff}
LIGHT_MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 0xff}
LIGHT_HOVER :: doui.Color{0, 0, 0, 12}
LIGHT_BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 0xff}
