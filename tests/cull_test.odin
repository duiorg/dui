package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:testing"

Cull_App :: struct {
	count:   int,
	buttons: bool,
	off:     bool,
	mark:    int,
	next:    int,
}

Cull_Mark :: struct {
	v: int,
}

cull_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cull_App)(data)
	ui.cull_disabled = state.off
	if dui.scroll(
		ui,
		{width = dui.grow(), height = dui.fixed(300), role = .Scroll_Area, label = "List"},
	) {
		for row_idx in 0 ..< state.count {
			if dui.column(ui, {key = u64(row_idx), width = dui.grow(), padding = dui.all(4)}) {
				if state.buttons {
					dui.button(ui, fmt.tprintf("Btn %d", row_idx), {key = u64(row_idx)})
				} else {
					dui.text(
						ui,
						fmt.tprintf(
							"Item %d says something long enough to wrap when the window gets narrow",
							row_idx,
						),
						{key = u64(row_idx), width = dui.grow()},
					)
				}

				if row_idx == 3 {
					mark := dui.state(ui, Cull_Mark)
					if mark.v == 0 {
						state.next += 1
						mark.v = state.next
					}
					state.mark = mark.v
				}
			}
		}
	}
}

cull_item :: proc(harness: ^dt.Harness, row_idx: int) -> dui.A11y_Node {
	label := fmt.tprintf(
		"Item %d says something long enough to wrap when the window gets narrow",
		row_idx,
	)
	return dt.find(harness, .Static_Text, label)
}

@(test)
cull_skips_offscreen :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 400,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	testing.expect(t, dui.culled_count(&harness.ui) > 300, "most rows skipped")
	testing.expect(
		t,
		len(harness.ui.nodes) < state.count + 100,
		"skipped rows are single placeholder nodes",
	)

	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -6000})
	culled_item := cull_item(&harness, 230)

	state.off = true
	dt.advance(&harness, 0.1)
	testing.expect_value(t, dui.culled_count(&harness.ui), 0)

	full_item := cull_item(&harness, 230)
	testing.expect_value(t, culled_item.rect, full_item.rect)
}

@(test)
cull_keeps_state :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 400,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	first := state.mark
	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -8000})
	dt.advance(&harness, 0.5)
	dt.wheel(&harness, dt.center(area), {0, 100000})

	testing.expect_value(t, state.mark, first)
	testing.expect_value(t, state.next, 1)
}

// A resize unculls the rows to measure them at the new width; the same frame culls the far ones
// again, so the next frame (a pointer move that needs none) shows the same tree.
@(test)
cull_resize_settles_in_its_frame :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 100,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	harness.size = {1200, 800}
	dt.frame(&harness)
	settled := len(harness.out.a11y)
	dt.frame(&harness)
	testing.expect(t, !harness.out.a11y_changed, "the tree settled in the resize frame")
	testing.expect_value(t, len(harness.out.a11y), settled)
	testing.expect(t, dui.culled_count(&harness.ui) > 0, "far rows culled again")
}

@(test)
cull_resize_matches_full_layout :: proc(t: ^testing.T) {
	culled_state := Cull_App {
		count = 300,
	}
	full_state := Cull_App {
		count = 300,
		off   = true,
	}

	culled_harness, full_harness: dt.Harness
	dt.start(&culled_harness, cull_app, &culled_state)
	dt.start(&full_harness, cull_app, &full_state)
	defer {
		dt.stop(&culled_harness)
		dt.stop(&full_harness)
	}

	for harness in ([]^dt.Harness{&culled_harness, &full_harness}) {
		area := dt.find(harness, .Scroll_Area, "List")
		dt.wheel(harness, dt.center(area), {0, -5000})
		harness.size = {260, 600}
		dt.advance(harness, 0.1)
	}
	testing.expect(t, dui.culled_count(&culled_harness.ui) > 0, "still skipping after resize")

	for row_idx in 0 ..< 300 {
		label := fmt.tprintf(
			"Item %d says something long enough to wrap when the window gets narrow",
			row_idx,
		)
		if !dt.has(&full_harness, .Static_Text, label) do continue

		full_rect := cull_item(&full_harness, row_idx).rect
		if full_rect.h == 0 do continue

		testing.expect_value(t, cull_item(&culled_harness, row_idx).rect, full_rect)
		break
	}
}

@(test)
cull_tab_reaches_skipped_rows :: proc(t: ^testing.T) {
	state := Cull_App {
		count   = 200,
		buttons = true,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	dt.click_on(&harness, .Button, "Btn 0")
	for _ in 0 ..< 40 {
		dt.key(&harness, .Tab)
	}

	focused := dt.focused(&harness)
	testing.expect_value(t, focused.label, "Btn 40")

	area := dt.find(&harness, .Scroll_Area, "List")
	focused_top_inside := focused.rect.y >= area.rect.y
	focused_bottom_inside := focused.rect.y + focused.rect.h <= area.rect.y + area.rect.h + 1
	testing.expect(
		t,
		focused.rect.h > 0 && focused_top_inside && focused_bottom_inside,
		"focused row visible",
	)
}

@(test)
cull_thumb_drag_builds_visible_rows :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 2000,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "List")
	bar_x := area.rect.x + area.rect.w - 6
	dt.move(&harness, {bar_x, area.rect.y + 10})
	dt.advance(&harness, 0.2)
	dt.press(&harness, {bar_x, area.rect.y + 10})

	for step in 1 ..= 40 {
		dt.move(&harness, {bar_x, area.rect.y + 10 + f32(step) * 6})
		testing.expect_value(t, len(harness.ui.uncull), 0)
	}

	scroll := dui.scroll_state(&harness.ui, area.id)
	testing.expect(t, scroll.offset.y > 1000, "thumb drag scrolls")
	dt.release(&harness, {bar_x, area.rect.y + 250})
}

Cull_Board :: struct {
	lists: int,
}

// A board of lists side by side in a sideways scroll, each list scrolling its own cards.
cull_board_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cull_Board)(data)
	if dui.scroll(
		ui,
		{
			dir = .Row,
			width = dui.grow(),
			height = dui.grow(),
			gap = 12,
			role = .Scroll_Area,
			label = "Board",
		},
		horizontal = true,
	) {
		for list_idx in 0 ..< state.lists {
			box := dui.Box {
				key     = u64(list_idx),
				width   = dui.fixed(280),
				padding = dui.all(8),
				role    = .Group,
				label   = fmt.tprintf("List %02d", list_idx),
			}
			if dui.column(ui, box) {
				if dui.scroll(
					ui,
					{width = dui.grow(), height = dui.fit(0, 500), gap = 8, key = u64(list_idx)},
				) {
					for card_idx in 0 ..< 4 {
						if dui.column(
							ui,
							{key = u64(card_idx), width = dui.grow(), padding = dui.all(6)},
						) {
							dui.button(
								ui,
								fmt.tprintf("Card %d-%d", list_idx, card_idx),
								{key = u64(card_idx)},
							)
						}
					}
				}
			}
		}
	}
}

// Every list in view shows all its cards, at each step of a sweep right and back.
@(test)
cull_sideways_scroll_brings_cards_back :: proc(t: ^testing.T) {
	state := Cull_Board {
		lists = 12,
	}
	harness: dt.Harness
	dt.start(&harness, cull_board_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	area := dt.find(&harness, .Scroll_Area, "Board")
	for step in 0 ..< 24 {
		dx: f32 = step < 12 ? -250 : 250
		dt.wheel(&harness, dt.center(area), {dx, 0})
		dt.advance(&harness, 0.1)
		for list_idx in 0 ..< state.lists {
			list, shown := dui.a11y_find(
				harness.out.a11y,
				.Group,
				fmt.tprintf("List %02d", list_idx),
			)
			if !shown do continue
			view := dui.rect_intersect(list.rect, area.rect)
			if view.w <= 0 do continue
			for card_idx in 0 ..< 4 {
				label := fmt.tprintf("Card %d-%d", list_idx, card_idx)
				testing.expectf(
					t,
					dt.has(&harness, .Button, label),
					"step %d: %s drawn",
					step,
					label,
				)
			}
		}
	}
}

@(test)
cull_remeasured_row_keeps_scroll_offset :: proc(t: ^testing.T) {
	moved := false
	harness: dt.Harness
	dt.start(&harness, proc(ui: ^dui.UI, data: rawptr) {
		moved := (^bool)(data)^
		if dui.scroll(ui, {width = dui.grow(), height = dui.fixed(200), role = .Scroll_Area, label = "List"}) {
			if dui.column(ui, {width = dui.grow()}) {
				rows := [2]dui.Box {
					{key = 1, width = dui.grow(), height = dui.fixed(20)},
					{key = 2, width = dui.grow(), height = dui.fixed(800)},
				}
				if moved {
					rows[0].height = dui.fixed(40)
					rows[1].height = dui.fixed(780)
					rows[0], rows[1] = rows[1], rows[0]
				}
				for row in rows {
					if dui.box(ui, row) {}
				}
			}
		}
	}, &moved)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -1000})
	scroll := dui.scroll_state(&harness.ui, area.id)
	testing.expect_value(t, scroll.offset.y, 620)
	moved = true
	dt.advance(&harness, 0.1)
	testing.expect_value(t, scroll.offset.y, 620)
}

Cull_Sized :: struct {
	memo:   bool,
	height: f32,
	builds: int,
}

cull_sized_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cull_Sized)(data)
	area := dui.Box {
		width  = dui.grow(),
		height = dui.fixed(300),
		role   = .Scroll_Area,
		label  = "List",
	}
	if dui.scroll(ui, area) {
		for row_idx in 0 ..< 200 {
			height: f32 = 40
			if row_idx == 150 do height = state.height

			box := dui.Box {
				key   = u64(row_idx),
				width = dui.grow(),
			}
			if state.memo {
				if dui.memo(ui, u64(height), box) {
					state.builds += 1
					if dui.box(ui, {height = dui.fixed(height)}) {}
				}
			} else {
				box.height = dui.fixed(height)
				if dui.box(ui, box) do state.builds += 1
			}
		}
	}
}

// A new fixed height or memo hash tells of a new size out of view, at the cost of building one row.
@(test)
cull_follows_sizes_the_app_tells_of :: proc(t: ^testing.T) {
	for memo in ([]bool{false, true}) {
		state := Cull_Sized {
			memo   = memo,
			height = 40,
		}
		harness: dt.Harness
		dt.start(&harness, cull_sized_app, &state)
		defer dt.stop(&harness)

		dt.advance(&harness, 0.5)
		area := dt.find(&harness, .Scroll_Area, "List")
		scroll := dui.scroll_state(&harness.ui, area.id)
		testing.expect_value(t, scroll.content.y, 200 * 40)

		state.builds = 0
		dt.frame(&harness)
		builds_before := state.builds

		for height in ([]f32{500, 10}) {
			state.height = height
			dt.frame(&harness)
			testing.expect_value(t, scroll.content.y, 199 * 40 + height)

			state.builds = 0
			dt.frame(&harness)
			testing.expect(t, state.builds <= builds_before + 1, "only the row that changed is built")
			dt.frame(&harness)
			testing.expect_value(t, scroll.content.y, 199 * 40 + height)
		}
	}
}

Cull_Grown_App :: struct {
	lines: int,
	tail:  int,
	blink: bool,
}

// A chat of 200 messages, the first of which goes on getting lines.
cull_grown_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cull_Grown_App)(data)
	box := dui.Box {
		width  = dui.grow(),
		height = dui.fixed(300),
		role   = .Scroll_Area,
		label  = "List",
	}
	if dui.scroll(ui, box) {
		for message in 0 ..< 200 {
			lines := 1
			if message == 0 do lines = state.lines
			if message == 199 do lines = state.tail
			if dui.column(ui, {key = u64(message), width = dui.grow()}) {
				for line in 0 ..< lines {
					dui.text(ui, fmt.tprintf("Message %d, line %d", message, line), {key = u64(line)})
				}
			}
		}
	}
	if state.blink do dui.wake(ui, ui.time + 0.5)
}

@(test)
culled_content_that_grew_is_measured_at_rest :: proc(t: ^testing.T) {
	state := Cull_Grown_App {
		lines = 1,
		tail  = 1,
	}
	harness: dt.Harness
	dt.start(&harness, cull_grown_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 1)
	list := dt.find(&harness, .Scroll_Area, "List")
	scroll := dui.scroll_state(&harness.ui, list.id)
	line_h := scroll.content.y / 200

	// Below the view.
	state.tail = 50
	dt.frame(&harness)
	dt.advance(&harness, 0.5)
	testing.expect_value(t, scroll.content.y, 249 * line_h)
	testing.expect(t, dui.culled_count(&harness.ui) > 100, "it is left out again")

	// Above it, where what is in view stays in its place.
	dt.wheel(&harness, dt.center(list), {0, -1500})
	dt.advance(&harness, 1)
	shown := dt.find(&harness, .Static_Text, "Message 80, line 0").rect
	testing.expect(t, shown.h > 0, "message 80 is in view")
	state.lines = 30
	dt.frame(&harness)
	dt.advance(&harness, 1)
	testing.expect_value(t, scroll.content.y, 278 * line_h)
	testing.expect_value(t, dt.find(&harness, .Static_Text, "Message 80, line 0").rect, shown)
}

@(test)
culled_content_is_not_measured_forever :: proc(t: ^testing.T) {
	state := Cull_Grown_App {
		lines = 1,
		tail  = 1,
	}
	harness: dt.Harness
	dt.start(&harness, cull_grown_app, &state)
	defer dt.stop(&harness)

	dt.frame(&harness)
	for _ in 0 ..< 3 {
		if harness.out.wake_at == 0 do break

		harness.time = harness.out.wake_at
		dt.frame(&harness)
	}
	testing.expect_value(t, harness.out.wake_at, 0)
	testing.expect(t, !harness.out.next_frame, "at rest nothing is asked for")

	// A caret that blinks for a minute brings 120 frames of its own, and few more.
	state.blink = true
	dt.frame(&harness)
	before := harness.frames
	dt.advance(&harness, 60)
	testing.expectf(t, harness.frames - before < 135, "%d frames in a minute", harness.frames - before)
}

// Two tall cells, one below the other and then side by side.
cull_grid_app :: proc(ui: ^dui.UI, data: rawptr) {
	side_by_side := (^bool)(data)^
	one := []dui.Size{dui.grow()}
	two := []dui.Size{dui.grow(), dui.grow()}
	if dui.grid(ui, {width = dui.grow(), columns = two if side_by_side else one}) {
		for cell in 0 ..< 6 {
			if dui.column(ui, {key = u64(cell), height = dui.fixed(1000)}) {
				dui.text(ui, fmt.tprintf("Cell %d", cell))
			}
		}
	}
}

@(test)
culled_cell_shows_when_columns_change :: proc(t: ^testing.T) {
	side_by_side := false
	harness: dt.Harness
	dt.start(&harness, cull_grid_app, &side_by_side)
	defer dt.stop(&harness)

	for _ in 0 ..< 3 do dt.frame(&harness)
	testing.expect(t, dui.culled_count(&harness.ui) > 0, "the last cells are left out")
	side_by_side = true
	dt.frame(&harness)
	shown := false
	for command in harness.out.commands {
		if command.kind == .Text && command.text == "Cell 1" do shown = true
	}
	testing.expect(t, shown, "the second cell is in view")
}

cull_narrow_app :: proc(ui: ^dui.UI, data: rawptr) {
	if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
		if dui.grid(ui, {width = dui.grow(), columns = {dui.grow(), dui.grow()}}) {
			for cell in 0 ..< 60 {
				box := dui.Box {
					key    = u64(cell),
					height = dui.fixed(100),
					role   = .Group,
					label  = fmt.tprintf("Cell %d", cell),
				}
				if dui.column(ui, box) do dui.text(ui, "Cell")
			}
		}
	}
}

// Cells left out of view don't hold the columns at the width they had.
@(test)
culled_cells_let_columns_get_narrower :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, cull_narrow_app, nil, {600, 400})
	defer dt.stop(&harness)

	for _ in 0 ..< 3 do dt.frame(&harness)
	testing.expect(t, dui.culled_count(&harness.ui) > 0, "the last cells are left out")
	testing.expect_value(t, dt.find(&harness, .Group, "Cell 1").rect.w, 300)

	// Shorter too, so that cells just seen go out of view as the columns change.
	harness.size = {400, 200}
	for _ in 0 ..< 3 do dt.frame(&harness)
	testing.expect_value(t, dt.find(&harness, .Group, "Cell 1").rect.w, 200)
}
