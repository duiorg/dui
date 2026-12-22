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
