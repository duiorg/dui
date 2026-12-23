package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

Rows_App :: struct {
	count:    int,
	mixed:    bool,
	tall:     f32,
	wraps:    bool,
	buttons:  bool,
	padding:  f32,
	gap:      f32,
	estimate: f32,
	reveal:   int,
	align:    dui.Rows_Align,
	id:       dui.Id,
	builds:   int,
	built:    [dynamic]int,
}

ROWS_VIEW :: 400

rows_height :: proc(state: ^Rows_App, row: int) -> f32 {
	if state.tall > 0 do return state.tall
	if state.mixed do return 20 + f32((row * 7919) % 5) * 15
	return 40
}

rows_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rows_App)(data)
	clear(&state.built)
	if state.reveal >= 0 && state.id != 0 {
		dui.rows_reveal(ui, state.id, state.reveal, state.align)
		state.reveal = -1
	}
	options := dui.Rows {
		height   = dui.fixed(ROWS_VIEW),
		padding  = {0, state.padding, 0, state.padding},
		gap      = state.gap,
		estimate = state.estimate,
		role     = .Scroll_Area,
		label    = "List",
	}
	if list, ok := dui.rows(ui, state.count, options); ok {
		state.id = list.id
		for row in dui.rows_next(ui, &list) {
			state.builds += 1
			append(&state.built, row)
			label := fmt.tprintf("Row %d", row)
			if state.wraps {
				if dui.box(ui, {width = dui.grow(), role = .Group, label = label}) {
					dui.text(
						ui,
						"many words that wrap onto more lines as the list gets narrower than it was",
					)
				}
			} else if state.buttons {
				if dui.box(
					ui,
					{
						width = dui.grow(),
						height = dui.fixed(rows_height(state, row)),
						role = .Group,
						label = label,
					},
				) {
					dui.button(ui, fmt.tprintf("Button %d", row))
				}
			} else {
				if dui.box(
					ui,
					{
						width = dui.grow(),
						height = dui.fixed(rows_height(state, row)),
						role = .Group,
						label = label,
					},
				) {}
			}
		}
	}
}

rows_start :: proc(harness: ^dt.Harness, state: ^Rows_App) {
	state.reveal = -1
	dt.start(harness, rows_app, state)
	dt.frame(harness)
}

rows_stop :: proc(harness: ^dt.Harness, state: ^Rows_App) {
	dt.stop(harness)
	delete(state.built)
}

rows_rect :: proc(harness: ^dt.Harness, row: int) -> (dui.Rect, bool) {
	return dt.drawn(harness, .Group, fmt.tprintf("Row %d", row))
}

rows_scroll :: proc(harness: ^dt.Harness, state: ^Rows_App) -> ^dui.Scroll_State {
	return dui.scroll_state(&harness.ui, state.id)
}

rows_jump :: proc(harness: ^dt.Harness, state: ^Rows_App, y: f32) {
	dui.scroll_to(&harness.ui, state.id, {0, y}, false)
	dt.tick(harness)
	dt.frame(harness)
}

// The first row whose top shows.
rows_first_shown :: proc(harness: ^dt.Harness, state: ^Rows_App) -> (int, dui.Rect) {
	for row in state.built {
		rect, ok := rows_rect(harness, row)
		if ok && rect.y >= 0 && rect.y < ROWS_VIEW do return row, rect
	}
	return -1, {}
}

// The rows built cover the view with no gap and no overlap.
rows_cover :: proc(
	t: ^testing.T,
	harness: ^dt.Harness,
	state: ^Rows_App,
	loc := #caller_location,
) {
	if state.count == 0 do return

	top, bottom: f32 = 1e9, -1e9
	for row, at in state.built {
		rect, ok := rows_rect(harness, row)
		testing.expect(t, ok, "a built row is drawn", loc = loc)
		if at > 0 && state.built[at - 1] == row - 1 {
			above, _ := rows_rect(harness, row - 1)
			testing.expectf(
				t,
				abs(above.y + above.h + state.gap - rect.y) < 0.01,
				"row %d follows row %d: %v %v",
				row,
				row - 1,
				above,
				rect,
				loc = loc,
			)
		}
		if rect.y + rect.h > 0 && rect.y < ROWS_VIEW {
			top = min(top, rect.y)
			bottom = max(bottom, rect.y + rect.h)
		}
	}
	first, _ := rows_rect(harness, state.built[0])
	testing.expectf(
		t,
		top <= 0 || (state.built[0] == 0 && first.y == state.padding),
		"rows reach the top: %v",
		top,
		loc = loc,
	)
	last_row := state.built[len(state.built) - 1]
	testing.expectf(
		t,
		bottom >= ROWS_VIEW || last_row == state.count - 1,
		"rows reach the bottom: %v",
		bottom,
		loc = loc,
	)
}

@(test)
rows_build_only_near_the_view :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 100_000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	testing.expect_value(t, len(state.built), ROWS_VIEW / 40 + 2)
	testing.expect_value(t, state.built[0], 0)

	rows_jump(&harness, &state, 40 * 50_000 + 10)
	testing.expect_value(t, len(state.built), ROWS_VIEW / 40 + 1 + 2 * 2)
	testing.expect_value(t, state.built[0], 50_000 - 2)
	first, rect := rows_first_shown(&harness, &state)
	testing.expect_value(t, first, 50_001)
	testing.expect_value(t, rect.y, 30)
	rows_cover(t, &harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	row := dt.find(&harness, .Group, "Row 50001")
	testing.expect_value(t, row.pos, 0)
	wrapper := harness.out.a11y[row.parent]
	testing.expect_value(t, wrapper.pos, 50_002)
	testing.expect_value(t, wrapper.size, 100_000)
	testing.expect(t, harness.out.a11y[wrapper.parent].id == list.id, "rows sit in the list")
}

@(test)
rows_mixed_heights_hold_still :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 10_000,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	rows_jump(&harness, &state, 200_000)
	rows_cover(t, &harness, &state)
	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))

	for step in 0 ..< 60 {
		delta: f32 = 30 if step < 40 else -45
		row, before := rows_first_shown(&harness, &state)
		dt.wheel(&harness, dt.center(list), {0, delta})
		after, ok := rows_rect(&harness, row)
		testing.expectf(t, ok, "row %d still built", row)
		testing.expectf(
			t,
			after.y == before.y + delta,
			"row %d moved %v, not %v",
			row,
			after.y - before.y,
			delta,
		)
		rows_cover(t, &harness, &state)
	}
}

@(test)
rows_top_and_end_are_exact :: proc(t: ^testing.T) {
	state := Rows_App {
		count   = 1000,
		mixed   = true,
		padding = 10,
		gap     = 4,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	rows_jump(&harness, &state, 3000)
	for _ in 0 ..< 400 {
		dt.wheel(&harness, dt.center(list), {0, 37})
		if rect, ok := rows_rect(&harness, 0); ok {
			testing.expectf(t, rect.y <= 10, "no gap above row 0: %v", rect.y)
		}
		if rows_scroll(&harness, &state).offset.y == 0 do break
	}
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 10)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 0)

	rows_jump(&harness, &state, 20_000)
	for _ in 0 ..< 2000 {
		dt.wheel(&harness, dt.center(list), {0, -37})
		if rect, ok := rows_rect(&harness, 999); ok {
			testing.expectf(
				t,
				rect.y + rect.h >= ROWS_VIEW - 10,
				"no gap below the last row: %v",
				rect,
			)
		}
		scroll := rows_scroll(&harness, &state)
		if scroll.offset.y >= scroll.content.y - scroll.view.y do break
	}
	end, _ := rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW - 10)
	rows_cover(t, &harness, &state)

	rows_jump(&harness, &state, 1e9)
	end, _ = rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW - 10)
	dt.wheel(&harness, dt.center(list), {0, -100})
	end, _ = rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW - 10)

	rows_jump(&harness, &state, 0)
	top, _ = rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 10)
}

@(test)
rows_reveal_by_index :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 10_000,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	state.reveal, state.align = 5000, .Start
	dt.frame(&harness)
	rect, ok := rows_rect(&harness, 5000)
	testing.expect(t, ok, "row 5000 built")
	testing.expect_value(t, rect.y, 0)
	rows_cover(t, &harness, &state)

	state.reveal, state.align = 8000, .End
	dt.frame(&harness)
	rect, _ = rows_rect(&harness, 8000)
	testing.expect_value(t, rect.y + rect.h, ROWS_VIEW)
	rows_cover(t, &harness, &state)

	state.reveal, state.align = 100, .Center
	dt.frame(&harness)
	rect, _ = rows_rect(&harness, 100)
	testing.expect(t, abs(rect.y + rect.h / 2 - ROWS_VIEW / 2) <= 0.5, "row 100 in the middle")

	before, _ := rows_rect(&harness, 101)
	state.reveal, state.align = 101, .Nearest
	dt.frame(&harness)
	after, _ := rows_rect(&harness, 101)
	testing.expect_value(t, after.y, before.y)

	state.reveal = 120
	dt.frame(&harness)
	rect, _ = rows_rect(&harness, 120)
	testing.expect_value(t, rect.y + rect.h, ROWS_VIEW)
}

@(test)
rows_width_change_measures_again :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1000,
		wraps = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	wide, _ := rows_rect(&harness, 0)
	harness.size.x = 300
	dt.tick(&harness)
	dt.frame(&harness)
	narrow, _ := rows_rect(&harness, 0)
	testing.expect(t, narrow.h > wide.h, "rows wrap when narrower")
	rows_cover(t, &harness, &state)
	content := rows_scroll(&harness, &state).content.y
	testing.expectf(
		t,
		abs(content - 1000 * narrow.h) < 1,
		"content from the new heights only: %v",
		content,
	)

	rows_jump(&harness, &state, 5000)
	rows_cover(t, &harness, &state)
}

@(test)
rows_count_grows_and_shrinks :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 100,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	rows_jump(&harness, &state, 1e9)
	end, _ := rows_rect(&harness, 99)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)

	state.count = 50
	dt.frame(&harness)
	end, _ = rows_rect(&harness, 49)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
	testing.expect_value(t, state.built[len(state.built) - 1], 49)
	rows_cover(t, &harness, &state)
	shown, before := rows_first_shown(&harness, &state)

	state.count = 200
	dt.frame(&harness)
	after, _ := rows_rect(&harness, shown)
	testing.expect_value(t, after.y, before.y)
	rows_cover(t, &harness, &state)

	state.count = 3
	dt.frame(&harness)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)
	testing.expect_value(t, len(state.built), 3)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 0)
}

@(test)
rows_empty_single_and_tall :: proc(t: ^testing.T) {
	state := Rows_App{}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(list), {0, -40})
	testing.expect_value(t, state.builds, 0)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 0)

	state.count = 1
	dt.frame(&harness)
	testing.expect_value(t, len(state.built), 1)
	row, _ := rows_rect(&harness, 0)
	testing.expect_value(t, row.y, 0)
	dt.wheel(&harness, dt.center(list), {0, -40})
	row, _ = rows_rect(&harness, 0)
	testing.expect_value(t, row.y, 0)

	state.count = 5
	state.tall = 1000
	dt.frame(&harness)
	dt.wheel(&harness, dt.center(list), {0, -100})
	row, _ = rows_rect(&harness, 0)
	testing.expect_value(t, row.y, -100)
	testing.expect_value(t, len(state.built), 1 + 2)
	rows_jump(&harness, &state, 1e9)
	row, _ = rows_rect(&harness, 4)
	testing.expect_value(t, row.y, ROWS_VIEW - 1000)
	rows_cover(t, &harness, &state)
}

@(test)
rows_a_million :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1_000_000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	rows_jump(&harness, &state, 1e9)
	end, _ := rows_rect(&harness, 999_999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
	testing.expect_value(t, rows_scroll(&harness, &state).content.y, 40_000_000)

	// Far down, f32 offsets step by 4: the rows still move by each pixel.
	for step in 1 ..= 10 {
		dt.wheel(&harness, dt.center(list), {0, 1})
		end, _ = rows_rect(&harness, 999_999)
		testing.expect_value(t, end.y + end.h, ROWS_VIEW + f32(step))
	}
	testing.expect(t, len(state.built) <= ROWS_VIEW / 40 + 1 + 2 * 2, "a screenful built")

	rows_jump(&harness, &state, 20_000_000)
	first, rect := rows_first_shown(&harness, &state)
	testing.expect_value(t, first, 500_000)
	testing.expect_value(t, rect.y, 0)
	rows_cover(t, &harness, &state)
}

@(test)
rows_keep_the_focused_row :: proc(t: ^testing.T) {
	state := Rows_App {
		count   = 1000,
		buttons = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	dt.click_on(&harness, .Button, "Button 2")
	testing.expect_value(t, dt.focused(&harness).label, "Button 2")

	rows_jump(&harness, &state, 20_000)
	// With the rows beside it, which focus would go to.
	testing.expect_value(t, state.built[0], 1)
	testing.expect_value(t, state.built[1], 2)
	testing.expect_value(t, state.built[2], 3)
	testing.expect(t, state.built[3] > 400, "the rest are near the view")
	testing.expect_value(t, dt.focused(&harness).label, "Button 2")
	rows_cover(t, &harness, &state)

	rows_jump(&harness, &state, 0)
	testing.expect_value(t, dt.focused(&harness).label, "Button 2")
	testing.expect_value(t, state.built[0], 0)
}

@(test)
rows_wheel_takes_one_build :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 100_000,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	dt.wheel(&harness, dt.center(list), {0, -20})
	for _ in 0 ..< 20 {
		runs := harness.runs
		dt.wheel(&harness, dt.center(list), {0, -20})
		testing.expect_value(t, harness.runs - runs, 1)
	}
	rows_cover(t, &harness, &state)
}

@(test)
rows_fill_holes_when_the_estimate_is_off :: proc(t: ^testing.T) {
	state := Rows_App {
		count    = 10_000,
		mixed    = true,
		estimate = 400,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)
	rows_cover(t, &harness, &state)

	state.estimate = 5
	rows_jump(&harness, &state, 100_000)
	rows_cover(t, &harness, &state)
	list := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(list), {0, 300})
	rows_cover(t, &harness, &state)
}

@(test)
rows_keys_tab_and_pointer_moves :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.click(&harness, dt.center(list))
	dt.key(&harness, .Down)
	row, rect := rows_first_shown(&harness, &state)
	testing.expect_value(t, row, 1)
	testing.expect_value(t, rect.y, 0)
	dt.key(&harness, .End)
	end, _ := rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
	dt.key(&harness, .Home)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)

	// Rows that ask nothing of the pointer run no frame as it moves over them.
	dt.move(&harness, dt.center(list))
	dui.input_pointer_move(&harness.ui, dt.center(list) + {3, 25})
	testing.expect(t, dui.pointer_move_unseen(&harness.ui), "a move over plain rows")
	dt.move(&harness, dt.center(list) + {3, 25})

	state.buttons = true
	dt.frame(&harness)
	dt.click_on(&harness, .Button, "Button 0")
	for _ in 0 ..< 30 do dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Button 30")
	focused := dt.focused(&harness)
	testing.expect(
		t,
		focused.rect.y >= 0 && focused.rect.y + focused.rect.h <= ROWS_VIEW,
		"Tab reveals the row",
	)
	rows_cover(t, &harness, &state)
}

@(test)
rows_restore_saved_offset :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 10_000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	saved := &harness.ui.saved
	saved.on = true
	saved.scrolls = make(map[dui.Id]dui.Vec2, 4)
	saved.scrolls[dui.sub_id(state.id, dui.SCROLL_TAG)] = {0, 4010}
	dt.frame(&harness)
	row, rect := rows_first_shown(&harness, &state)
	testing.expect_value(t, row, 101)
	testing.expect_value(t, rect.y, 30)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 4010)
	rows_cover(t, &harness, &state)

	// An offset past the end waits for the rows, without building twice a frame meanwhile.
	saved.scrolls[dui.sub_id(state.id, dui.SCROLL_TAG)] = {0, 10_000_000}
	runs := harness.runs
	dt.frame(&harness)
	testing.expect_value(t, harness.runs - runs, 1)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 4010)
	state.count = 1_000_000
	dt.frame(&harness)
	row, rect = rows_first_shown(&harness, &state)
	testing.expect_value(t, row, 250_000)
	testing.expect_value(t, rect.y, 0)
}

Rows_Case :: struct {
	count:    int,
	skip:     bool,
	break_at: int,
	selects:  bool,
	nested:   bool,
	plain:    bool,
	buttons:  bool,
	empty:    bool,
	fields:   bool,
	hidden:   bool,
	follow:   bool,
	last_h:   f32,
	id:       dui.Id,
	note:     strings.Builder,
	built:    [dynamic]int,
}

rows_case_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rows_Case)(data)
	clear(&state.built)
	if dui.column(
		ui,
		{width = dui.grow(), height = dui.fixed(ROWS_VIEW), select_text = state.selects},
	) {
		if state.hidden do return
		if state.plain {
			if dui.scroll(
				ui,
				{width = dui.grow(), height = dui.grow(), role = .Scroll_Area, label = "List"},
			) {
				for row in 0 ..< state.count {
					label := fmt.tprintf("Row %d", row)
					if dui.box(
						ui,
						{
							key = u64(row),
							width = dui.grow(),
							height = dui.fixed(40),
							role = .Group,
							label = label,
						},
					) {
						dui.text(ui, label)
					}
				}
			}
			return
		}
		options := dui.Rows {
			role   = .Scroll_Area,
			label  = "List",
			follow = state.follow,
		}
		if list, ok := dui.rows(ui, state.count, options); ok {
			state.id = list.id
			if state.skip do return
			for row in dui.rows_next(ui, &list) {
				append(&state.built, row)
				label := fmt.tprintf("Row %d", row)
				height: f32 = 40
				if row == state.count - 1 && state.last_h > 0 do height = state.last_h
				switch {
				case state.nested && row == 0:
					if dui.box(ui, {width = dui.grow(), role = .Group, label = label}) {
						if dui.scroll(
							ui,
							{
								width = dui.grow(),
								height = dui.fixed(100),
								role = .Scroll_Area,
								label = "Inner",
							},
						) {
							for line in 0 ..< 1000 {
								dui.text(ui, fmt.tprintf("Line %d", line), {key = u64(line)})
							}
						}
					}
				case state.empty:
				case state.fields && row == 3:
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(height),
							role = .Group,
							label = label,
						},
					) {
						dui.field(ui, &state.note, {label = "Note", width = dui.fixed(300)})
					}
				case state.buttons:
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(height),
							role = .Group,
							label = label,
						},
					) {
						dui.button(ui, fmt.tprintf("Button %d", row))
					}
				case state.selects:
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(height),
							role = .Group,
							label = label,
						},
					) {
						dui.text(ui, label)
					}
				case:
					if dui.box(
						ui,
						{
							width = dui.grow(),
							height = dui.fixed(height),
							role = .Group,
							label = label,
						},
					) {}
				}
				if state.break_at > 0 && len(state.built) >= state.break_at do break
			}
		}
	}
	if state.buttons || state.fields do dui.button(ui, "After")
}

rows_case_start :: proc(harness: ^dt.Harness, state: ^Rows_Case) {
	dt.start(harness, rows_case_app, state)
	dt.frame(harness)
}

rows_case_stop :: proc(harness: ^dt.Harness, state: ^Rows_Case) {
	dt.stop(harness)
	delete(state.built)
	strings.builder_destroy(&state.note)
}

rows_case_jump :: proc(harness: ^dt.Harness, state: ^Rows_Case, y: f32) {
	dui.scroll_to(&harness.ui, state.id, {0, y}, false)
	dt.tick(harness)
	dt.frame(harness)
}

// A trackpad's small deltas add up, even from the end.
@(test)
rows_small_trackpad_deltas_leave_the_end :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 1000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	rows_case_jump(&harness, &state, 1e9)
	end, _ := rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)

	for _ in 0 ..< 10 {
		dt.tick(&harness)
		dui.input_wheel(&harness.ui, {0, 0.4}, dt.center(list), precise = true)
		dt.frame(&harness)
	}
	end, _ = rows_rect(&harness, 999)
	testing.expectf(
		t,
		end.y + end.h >= ROWS_VIEW + 3.5,
		"ten 0.4 px moves up leave the end: bottom at %v",
		end.y + end.h,
	)
}

// A frame that builds no row (a loading state, an early return) keeps the list's place.
@(test)
rows_a_frame_without_rows_keeps_the_place :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 1000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	rows_case_jump(&harness, &state, 20_000)
	before, _ := rows_rect(&harness, 500)
	testing.expect_value(t, before.y, 0)

	state.skip = true
	dt.frame(&harness)
	state.skip = false
	dt.frame(&harness)
	after, ok := rows_rect(&harness, 500)
	testing.expect(t, ok, "row 500 still shown")
	testing.expect_value(t, after.y, 0)
}

// A break out of the loop before the first row in view (overscan rows come first) keeps the
// place too, and doesn't build the frame again.
@(test)
rows_break_keeps_the_place :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 1000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	rows_case_jump(&harness, &state, 20_000)
	state.break_at = 1
	runs := harness.runs
	dt.frame(&harness)
	testing.expect_value(t, harness.runs - runs, 1)
	state.break_at = 4
	runs = harness.runs
	dt.frame(&harness)
	testing.expect_value(t, harness.runs - runs, 1)
	state.break_at = 0
	dt.frame(&harness)
	after, ok := rows_rect(&harness, 500)
	testing.expect(t, ok, "row 500 still shown")
	testing.expect_value(t, after.y, 0)
}

// Tab order covers every row of a list up to ROWS_MAX_BUILT, as it does in a culled scroll.
@(test)
rows_shift_tab_into_the_list :: proc(t: ^testing.T) {
	state := Rows_Case {
		count   = 1000,
		buttons = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	dt.click_on(&harness, .Button, "After")
	dt.key(&harness, .Tab, {.Shift})
	testing.expect_value(t, dt.focused(&harness).label, "Button 999")
}

// Rows that build nothing measure 0 high: the list still builds only a few a frame.
@(test)
rows_empty_rows_build_little :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 100_000,
		empty = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	dt.tick(&harness)
	dt.frame(&harness)
	testing.expectf(
		t,
		len(state.built) < 100,
		"rows of nothing built %d rows in a frame",
		len(state.built),
	)
}

// Select all + copy in a region around a list copies every row, as with a plain scroll.
@(test)
rows_copy_all_copies_every_row :: proc(t: ^testing.T) {
	for plain in ([]bool{true, false}) {
		state := Rows_Case {
			count   = 50,
			selects = true,
			plain   = plain,
		}
		harness: dt.Harness
		rows_case_start(&harness, &state)
		defer rows_case_stop(&harness, &state)

		row, _ := rows_rect(&harness, 1)
		dt.click(&harness, {row.x + 5, row.y + row.h / 2})
		dt.key(&harness, .A, {.Cmd})
		dt.key(&harness, .C, {.Cmd})
		copied := dt.clipboard(&harness)
		what := "a plain scroll" if plain else "rows"
		testing.expectf(
			t,
			strings.contains(copied, "Row 49"),
			"%s: copy holds the last row: %q",
			what,
			copied,
		)
	}
}

// Culling stays on inside a row: a scroll area in it builds only what is near its view.
@(test)
rows_scroll_inside_a_row_still_culls :: proc(t: ^testing.T) {
	state := Rows_Case {
		count  = 3,
		nested = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	for _ in 0 ..< 5 {
		dt.tick(&harness)
		dt.frame(&harness)
	}
	texts := 0
	for node in harness.ui.nodes {
		if node.kind == .Text do texts += 1
	}
	testing.expectf(
		t,
		texts < 100,
		"a 100 px scroll of 1000 lines inside a row built %d text nodes",
		texts,
	)
}

// Far down a long list, where f32 offsets step by 4, a scroll_to a few px away still moves.
@(test)
rows_small_scroll_to_far_down :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 1_000_000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	rows_case_jump(&harness, &state, 39_000_000)
	before, ok := rows_rect(&harness, 975_000)
	testing.expect(t, ok, "row 975000 shown")
	testing.expect_value(t, before.y, 0)

	scroll := dui.scroll_state(&harness.ui, state.id)
	rows_case_jump(&harness, &state, scroll.offset.y + 12)
	after, _ := rows_rect(&harness, 975_000)
	testing.expect_value(t, after.y, -12)
}

// rows_reveal stops a glide on its way, so the list stays on the row.
@(test)
rows_reveal_stops_a_glide :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 10_000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	harness.ui.styles.motion = 1
	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	dt.wheel(&harness, dt.center(list), {0, -2000})
	dui.rows_reveal(&harness.ui, state.id, 5000, .Start)
	dt.tick(&harness)
	dt.frame(&harness)
	dt.advance(&harness, 2)
	rect, ok := rows_rect(&harness, 5000)
	testing.expect(t, ok, "row 5000 shown")
	testing.expect_value(t, rect.y, 0)
}

@(test)
rows_follow_the_end :: proc(t: ^testing.T) {
	state := Rows_Case {
		count  = 5,
		follow = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)

	for count in ([]int{30, 31, 40}) {
		state.count = count
		dt.frame(&harness)
		end, ok := rows_rect(&harness, count - 1)
		testing.expectf(t, ok, "row %d built", count - 1)
		testing.expectf(
			t,
			end.y + end.h == ROWS_VIEW,
			"%d rows: the last ends at the bottom: %v",
			count,
			end,
		)
	}

	state.last_h = 150
	dt.frame(&harness)
	end, _ := rows_rect(&harness, 39)
	testing.expect_value(t, end.h, 150)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)

	// Scrolled up, rows added at the end move nothing.
	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	dt.wheel(&harness, dt.center(list), {0, 100})
	row, shown := rows_rect(&harness, 35)
	testing.expect(t, shown, "row 35 shown")
	for count in ([]int{41, 60}) {
		state.count = count
		dt.frame(&harness)
		after, ok := rows_rect(&harness, 35)
		testing.expect(t, ok, "row 35 still shown")
		testing.expect_value(t, after.y, row.y)
	}

	// Back at the end, it follows again.
	rows_case_jump(&harness, &state, 1e9)
	state.count = 70
	dt.frame(&harness)
	end, _ = rows_rect(&harness, 69)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
}

@(test)
rows_restore_the_row_with_uneven_heights :: proc(t: ^testing.T) {
	state := Rows_App {
		count    = 10_000,
		mixed    = true,
		estimate = 90,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	// As saved_parse leaves a state file's rows and scroll lines.
	key := dui.sub_id(state.id, dui.SCROLL_TAG)
	saved := &harness.ui.saved
	saved.on = true
	saved.scrolls = make(map[dui.Id]dui.Vec2, 4)
	saved.rows = make(type_of(saved.rows), 4)
	saved.scrolls[key] = {0, 123_456}
	saved.rows[key] = {
		row   = 5000,
		inset = 7,
	}
	dt.frame(&harness)
	rect, ok := rows_rect(&harness, 5000)
	testing.expect(t, ok, "row 5000 built")
	testing.expect_value(t, rect.y, -7)
	rows_cover(t, &harness, &state)
	testing.expect_value(t, len(saved.rows), 0)
	testing.expect_value(t, len(saved.scrolls), 0)

	// A saved row past the count waits for it.
	saved.rows[key] = {
		row   = 20_000,
		inset = 0,
	}
	dt.frame(&harness)
	rect, _ = rows_rect(&harness, 5000)
	testing.expect_value(t, rect.y, -7)
	state.count = 30_000
	dt.frame(&harness)
	rect, ok = rows_rect(&harness, 20_000)
	testing.expect(t, ok, "row 20000 built")
	testing.expect_value(t, rect.y, 0)
}

@(test)
rows_smooth_glides :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1_000_000,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	harness.ui.styles.motion = 1
	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	for y in ([]f32{2000, 30_000_000}) {
		rows_jump(&harness, &state, y)
		row, before := rows_first_shown(&harness, &state)
		dt.wheel(&harness, dt.center(list), {0, -30})
		dt.tick(&harness)
		dt.frame(&harness)
		rows_cover(t, &harness, &state)
		dt.advance(&harness, 2)
		after, ok := rows_rect(&harness, row)
		testing.expectf(t, ok, "row %d still built", row)
		testing.expectf(
			t,
			after.y == before.y - 30,
			"at %v the glide moved row %d by %v",
			y,
			row,
			after.y - before.y,
		)
		rows_cover(t, &harness, &state)
	}
}

@(test)
rows_precise_trackpad_deltas :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1_000_000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	for y in ([]f32{0, 39_000_000}) {
		rows_jump(&harness, &state, y)
		row, before := rows_first_shown(&harness, &state)
		for _ in 0 ..< 20 {
			dt.tick(&harness)
			dui.input_wheel(&harness.ui, {0, -0.25}, dt.center(list), precise = true)
			dt.frame(&harness)
		}
		after, _ := rows_rect(&harness, row)
		testing.expectf(
			t,
			after.y == before.y - 5,
			"at %v, 20 moves of 0.25 px moved row %d %v",
			y,
			row,
			after.y - before.y,
		)
		rows_cover(t, &harness, &state)
	}
}

@(test)
rows_drag_the_thumb :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1000,
		mixed = true,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)
	harness.ui.system.scrollbars = .Always
	dt.advance(&harness, 0.5)

	list := dt.find(&harness, .Scroll_Area, "List")
	bar_x := list.rect.x + list.rect.w - 6
	dt.drag(&harness, {bar_x, list.rect.y + 5}, {bar_x, list.rect.y + 200})
	first, _ := rows_first_shown(&harness, &state)
	testing.expectf(
		t,
		first > 300 && first < 700,
		"half way down the bar is about half way down the rows: %d",
		first,
	)
	rows_cover(t, &harness, &state)

	dt.drag(&harness, {bar_x, list.rect.y + 200}, {bar_x, list.rect.y + 1000})
	end, _ := rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
	rows_cover(t, &harness, &state)

	dt.drag(&harness, {bar_x, list.rect.y + ROWS_VIEW - 5}, {bar_x, list.rect.y - 1000})
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)
}

@(test)
rows_page_up_and_down :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.click(&harness, dt.center(list))
	dt.key(&harness, .Page_Down)
	page := rows_scroll(&harness, &state).offset.y
	testing.expectf(
		t,
		page > ROWS_VIEW / 2 && page <= ROWS_VIEW,
		"a page is about the view: %v",
		page,
	)
	row := int(page / 40)
	rect, _ := rows_rect(&harness, row)
	testing.expect_value(t, rect.y, f32(row) * 40 - page)
	rows_cover(t, &harness, &state)

	dt.key(&harness, .Page_Down)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 2 * page)
	dt.key(&harness, .Page_Up)
	dt.key(&harness, .Page_Up)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 0)
}

Rows_Pair :: struct {
	ids:   [2]dui.Id,
	built: [2]int,
}

rows_pair_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Rows_Pair)(data)
	if dui.row(ui, {width = dui.grow(), height = dui.fixed(ROWS_VIEW)}) {
		for name, side in ([]string{"A", "B"}) {
			state.built[side] = 0
			options := dui.Rows {
				key   = u64(side),
				role  = .Scroll_Area,
				label = name,
			}
			if list, ok := dui.rows(ui, 10_000, options); ok {
				state.ids[side] = list.id
				for row in dui.rows_next(ui, &list) {
					state.built[side] += 1
					label := fmt.tprintf("%s %d", name, row)
					if dui.box(
						ui,
						{width = dui.grow(), height = dui.fixed(40), role = .Group, label = label},
					) {}
				}
			}
		}
	}
}

@(test)
rows_two_lists_in_a_frame :: proc(t: ^testing.T) {
	state: Rows_Pair
	harness: dt.Harness
	dt.start(&harness, rows_pair_app, &state)
	defer dt.stop(&harness)
	dt.frame(&harness)

	testing.expect(t, state.ids[0] != state.ids[1], "two lists, two ids")
	testing.expect_value(t, state.built, [2]int{12, 12})

	a := dt.find(&harness, .Scroll_Area, "A")
	dt.move(&harness, dt.center(a))
	dt.wheel(&harness, dt.center(a), {0, -100})
	dui.scroll_to(&harness.ui, state.ids[1], {0, 200_000}, false)
	dt.tick(&harness)
	dt.frame(&harness)
	row, _ := dt.drawn(&harness, .Group, "A 2")
	testing.expect_value(t, row.y, -20)
	row, _ = dt.drawn(&harness, .Group, "B 5000")
	testing.expect_value(t, row.y, 0)
	testing.expect(t, state.built[0] < 20 && state.built[1] < 20, "each builds a screenful")
}

// A list that isn't built for a frame starts again from its top, as a scroll area does.
@(test)
rows_a_list_that_goes_and_comes_back :: proc(t: ^testing.T) {
	state := Rows_Case {
		count = 1000,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	rows_case_jump(&harness, &state, 20_000)
	state.hidden = true
	dt.frame(&harness)
	testing.expect(t, !dt.has(&harness, .Scroll_Area, "List"), "the list is gone")
	state.hidden = false
	dt.frame(&harness)
	dt.frame(&harness)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)
	testing.expect(t, len(state.built) < 20, "a screenful built")

	list := dt.find(&harness, .Scroll_Area, "List")
	dt.move(&harness, dt.center(list))
	dt.wheel(&harness, dt.center(list), {0, -40})
	top, _ = rows_rect(&harness, 1)
	testing.expect_value(t, top.y, 0)
}

@(test)
rows_field_keeps_its_text :: proc(t: ^testing.T) {
	state := Rows_Case {
		count  = 1000,
		fields = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Note")
	dt.type(&harness, "abc")
	// Focused, the field's row stays built while away, and takes keys.
	rows_case_jump(&harness, &state, 20_000)
	dt.type(&harness, "d")
	rows_case_jump(&harness, &state, 0)
	testing.expect_value(t, dt.find(&harness, .Text_Field, "Note").value, "abcd")
	testing.expect_value(t, dt.focused(&harness).label, "Note")

	dui.blur(&harness.ui)
	rows_case_jump(&harness, &state, 20_000)
	testing.expect(t, !dt.has(&harness, .Text_Field, "Note"), "the row is gone without focus")
	rows_case_jump(&harness, &state, 0)
	testing.expect_value(t, dt.find(&harness, .Text_Field, "Note").value, "abcd")
	dt.click_on(&harness, .Text_Field, "Note")
	dt.key(&harness, .End)
	dt.type(&harness, "e")
	testing.expect_value(t, strings.to_string(state.note), "abcde")
}

@(test)
rows_nested_scroll_in_a_row :: proc(t: ^testing.T) {
	state := Rows_Case {
		count  = 100,
		nested = true,
	}
	harness: dt.Harness
	rows_case_start(&harness, &state)
	defer rows_case_stop(&harness, &state)

	inner := dt.find(&harness, .Scroll_Area, "Inner")
	dt.move(&harness, dt.center(inner))
	dt.wheel(&harness, dt.center(inner), {0, -40})
	testing.expect_value(t, dui.scroll_state(&harness.ui, inner.id).offset.y, 40)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)

	below, _ := rows_rect(&harness, 5)
	at := dui.Vec2{below.x + 10, below.y + 10}
	// After the wheel gesture over the inner scroll has ended.
	harness.time += 1
	dt.move(&harness, at)
	dt.wheel(&harness, at, {0, -30})
	top, _ = rows_rect(&harness, 0)
	testing.expect_value(t, top.y, -30)
	testing.expect_value(t, dui.scroll_state(&harness.ui, inner.id).offset.y, 40)
}

@(test)
rows_count_to_zero_and_back :: proc(t: ^testing.T) {
	state := Rows_App {
		count = 1000,
	}
	harness: dt.Harness
	rows_start(&harness, &state)
	defer rows_stop(&harness, &state)

	rows_jump(&harness, &state, 20_000)
	state.count = 0
	dt.frame(&harness)
	testing.expect_value(t, len(state.built), 0)
	testing.expect_value(t, rows_scroll(&harness, &state).offset.y, 0)
	testing.expect_value(t, rows_scroll(&harness, &state).content.y, 0)

	state.count = 1000
	dt.frame(&harness)
	dt.frame(&harness)
	top, _ := rows_rect(&harness, 0)
	testing.expect_value(t, top.y, 0)
	testing.expect_value(t, len(state.built), ROWS_VIEW / 40 + 2)
	rows_cover(t, &harness, &state)
	rows_jump(&harness, &state, 1e9)
	end, _ := rows_rect(&harness, 999)
	testing.expect_value(t, end.y + end.h, ROWS_VIEW)
}

// Nothing bounds its height: it is as tall as all its rows, at once and not a few rows at a time.
@(test)
rows_as_tall_as_its_content_comes_to_rest :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		builds := (^int)(data)
		if dui.scroll(ui, {width = dui.grow(), height = dui.grow(), role = .Scroll_Area, label = "Page"}) {
			if list, ok := dui.rows(ui, 1000, {role = .Group, label = "List"}); ok {
				for row in dui.rows_next(ui, &list) do dui.text(ui, fmt.tprintf("Row %d", row))
			}
		}
		builds^ += 1
	}
	builds := 0
	harness: dt.Harness
	dt.start(&harness, app, &builds)
	defer dt.stop(&harness)

	for _ in 0 ..< 4 do dt.frame(&harness)
	page := dt.find(&harness, .Scroll_Area, "Page")
	row_h := dt.find(&harness, .Static_Text, "Row 0").rect.h
	testing.expect_value(t, dui.scroll_state(&harness.ui, page.id).content.y, row_h * 1000)
	testing.expectf(t, builds < 12, "%d builds", builds)
}
