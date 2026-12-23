package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:testing"

// Keyed rows with a button each, that come and go while the focused one is out of view.
Focus_Gone_App :: struct {
	keys:  [dynamic]u64,
	plain: bool,
}

focus_gone_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Focus_Gone_App)(data)
	if state.plain {
		box := dui.Box {
			width  = dui.grow(),
			height = dui.fixed(300),
			role   = .Scroll_Area,
			label  = "List",
		}
		if dui.scroll(ui, box) {
			for key in state.keys do focus_gone_row(ui, key)
		}
		return
	}

	options := dui.Rows {
		height = dui.fixed(300),
		role   = .Scroll_Area,
		label  = "List",
		// Kept beside them, as an app would its own ids.
		row_keys = state.keys[:],
	}
	if list, ok := dui.rows(ui, len(state.keys), options); ok {
		for row in dui.rows_next(ui, &list) do focus_gone_row(ui, state.keys[row])
	}
}

focus_gone_row :: proc(ui: ^dui.UI, key: u64) {
	if dui.column(ui, {key = key, width = dui.grow(), height = dui.fixed(40)}) {
		dui.button(ui, fmt.tprintf("Btn %d", key), {key = key})
	}
}

// Starts with the button of row 3 focused by a click, and scrolled far below it.
focus_gone_start :: proc(harness: ^dt.Harness, state: ^Focus_Gone_App, count: int) {
	for key in 0 ..< count do append(&state.keys, u64(key))
	dt.start(harness, focus_gone_app, state)
	dt.frame(harness)

	dt.click_on(harness, .Button, "Btn 3")
	area := dt.find(harness, .Scroll_Area, "List")
	dt.wheel(harness, dt.center(area), {0, -6000})
	dt.advance(harness, 0.5)
}

focus_gone_stop :: proc(harness: ^dt.Harness, state: ^Focus_Gone_App) {
	dt.stop(harness)
	delete(state.keys)
}

@(test)
rows_keep_focus_when_rows_come_and_go_above :: proc(t: ^testing.T) {
	// dui never builds all the rows of the second.
	for count in ([]int{1000, 10_000}) {
		state: Focus_Gone_App
		harness: dt.Harness
		focus_gone_start(&harness, &state, count)
		defer focus_gone_stop(&harness, &state)

		inject_at(&state.keys, 0, 50_000)
		dt.frame(&harness)
		testing.expect_value(t, dt.focused(&harness).label, "Btn 3")

		ordered_remove(&state.keys, 0)
		ordered_remove(&state.keys, 0)
		dt.frame(&harness)
		testing.expect_value(t, dt.focused(&harness).label, "Btn 3")
	}
}

// As many rows come as go, or they come in more than one place: the count doesn't say where the
// focused row is now.
@(test)
rows_keep_focus_when_the_rows_change_about :: proc(t: ^testing.T) {
	state: Focus_Gone_App
	harness: dt.Harness
	focus_gone_start(&harness, &state, 1000)
	defer focus_gone_stop(&harness, &state)

	row := state.keys[3]
	ordered_remove(&state.keys, 3)
	inject_at(&state.keys, 20, row)
	dt.frame(&harness)
	testing.expect_value(t, dt.focused(&harness).label, "Btn 3")

	inject_at(&state.keys, 0, 50_000)
	append(&state.keys, 50_001)
	dt.frame(&harness)
	testing.expect_value(t, dt.focused(&harness).label, "Btn 3")
}

@(test)
focus_goes_to_the_row_beside_when_out_of_view :: proc(t: ^testing.T) {
	Case :: struct {
		plain: bool,
		count: int,
	}
	for test_case in ([]Case{{true, 1000}, {false, 1000}, {false, 10_000}}) {
		state := Focus_Gone_App {
			plain = test_case.plain,
		}
		harness: dt.Harness
		focus_gone_start(&harness, &state, test_case.count)
		defer focus_gone_stop(&harness, &state)

		ordered_remove(&state.keys, 3)
		dt.frame(&harness)
		testing.expect_value(t, dt.focused(&harness).label, "Btn 2")

		// And so on from there, one at a time.
		dt.advance(&harness, 0.5)
		ordered_remove(&state.keys, 2)
		dt.frame(&harness)
		testing.expect_value(t, dt.focused(&harness).label, "Btn 1")
	}
}

// The rows beside the focused one go away with it, so the one to take focus was not built.
@(test)
focus_goes_past_rows_gone_together :: proc(t: ^testing.T) {
	Case :: struct {
		plain:    bool,
		count:    int,
		from, to: int,
		focused:  string,
	}
	cases := []Case {
		{true, 1000, 2, 4, "Btn 1"},
		{false, 1000, 2, 4, "Btn 1"},
		{false, 10_000, 2, 4, "Btn 1"},
		{true, 1000, 0, 5, "Btn 6"},
		{false, 1000, 0, 5, "Btn 6"},
		{false, 10_000, 0, 5, "Btn 6"},
	}
	for test_case in cases {
		state := Focus_Gone_App {
			plain = test_case.plain,
		}
		harness: dt.Harness
		focus_gone_start(&harness, &state, test_case.count)
		defer focus_gone_stop(&harness, &state)

		remove_range(&state.keys, test_case.from, test_case.to + 1)
		dt.frame(&harness)
		testing.expectf(
			t,
			dt.focused(&harness).label == test_case.focused,
			"%v: focus went to %q",
			test_case,
			dt.focused(&harness).label,
		)
	}
}

focus_beside_list_app :: proc(ui: ^dui.UI, data: rawptr) {
	dui.button(ui, "Above")
	focus_gone_app(ui, data)
}

// The stop beside the focused button is the first row of a list scrolled away from it.
@(test)
focus_beside_a_scrolled_list_comes_to_rest :: proc(t: ^testing.T) {
	state: Focus_Gone_App
	for key in 0 ..< 1000 do append(&state.keys, u64(key))
	defer delete(state.keys)
	harness: dt.Harness
	dt.start(&harness, focus_beside_list_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Above")
	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -6000})
	dt.advance(&harness, 2)
	builds := harness.runs
	dt.frame(&harness)
	testing.expect_value(t, harness.runs - builds, 1)
	testing.expect(t, !harness.out.next_frame, "at rest nothing is asked for")
}
