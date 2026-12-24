package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

// What shows once a frame is over is what goes on showing: a window sleeps until the next event,
// so anything left for a later frame stays wrong on screen.

Settle_App :: struct {
	loaded: bool,
	closed: bool,
	on:     bool,
	levels: []string,
	query:  strings.Builder,
	picked: int,
}

commands_text :: proc(harness: ^dt.Harness, text: string) -> (dui.Rect, bool) {
	for command in harness.out.commands {
		if command.kind == .Text && command.text == text do return command.rect, true
	}
	return {}, false
}

@(test)
settle_filled_out_of_view_shows_when_it_moves_in :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
			if !state.closed {
				if dui.box(ui, {width = dui.grow(), height = dui.fixed(4000)}) do dui.text(ui, "Section")
			}
			if dui.column(ui, {width = dui.grow()}) {
				if state.loaded do dui.text(ui, "Result")
			}
		}
	}
	state: Settle_App
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)
	dt.advance(&harness, 1)

	state.loaded = true
	dt.frame(&harness)
	state.closed = true
	dt.frame(&harness)

	_, shown := commands_text(&harness, "Result")
	testing.expect(t, shown, "what was filled out of view shows in the frame that brings it in")
}

@(test)
settle_breadcrumb_keeps_levels_that_fit :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		if dui.row(ui, {padding = dui.all(12), gap = 8}) {
			if dui.row(ui, {border = {0, 0, 0, 255}, border_width = 1}) do dui.breadcrumb(ui, state.levels)
			dui.button(ui, "Edit")
		}
	}
	trails := [][]string{{"Home", "src", "ui"}, {"a", "b", "c"}, {"Home", "Projects", "Designs"}}
	for levels in trails {
		state := Settle_App {
			levels = levels,
		}
		harness: dt.Harness
		dt.start(&harness, app, &state)
		defer dt.stop(&harness)

		for _ in 0 ..< 3 {
			runs := harness.runs
			dt.frame(&harness)
			testing.expectf(t, harness.runs - runs == 1, "%v: built %d times for nothing", levels, harness.runs - runs)
			_, shown := commands_text(&harness, levels[1])
			testing.expectf(t, shown, "%v: a level is hidden with room for it", levels)
		}
	}
}

@(test)
settle_toolbar_overflows_as_a_label_grows :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		if dui.column(ui, {width = dui.grow()}) {
			if dui.toolbar(ui) {
				dui.toolbar_button(ui, "Open")
				label := "Sync"
				if state.on do label = "Synchronising every file with the server"
				dui.toolbar_button(ui, label, {key = 7})
				dui.toolbar_button(ui, "Share")
				dui.toolbar_button(ui, "Export")
			}
		}
	}
	state: Settle_App
	harness: dt.Harness
	dt.start(&harness, app, &state, {420, 360})
	defer dt.stop(&harness)
	dt.frame(&harness)

	for on in ([]bool{true, false}) {
		state.on = on
		dt.frame(&harness)
		_, more := commands_text(&harness, "»")
		testing.expectf(t, more == on, "label long: %v, but overflow shown: %v", on, more)
		if rect, shown := commands_text(&harness, "Export"); shown {
			testing.expect(t, rect.x + rect.w <= 420, "a button is cut off")
		}
	}
}

// For a while a toolbar holds more than its first items: two more, or a gap between them.
Settle_Toolbar :: struct {
	more: bool,
	gap:  bool,
}

settle_toolbar_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Settle_Toolbar)(data)
	if dui.column(ui, {width = dui.grow()}) {
		if dui.toolbar(ui) {
			for label, i in ([]string{"Open", "Save", "Share", "Export", "Print"}) {
				if i >= 3 && !state.more do break
				if i == 2 && state.gap do dui.gap(ui, 120)
				dui.toolbar_button(ui, label, {key = u64(i)})
			}
		}
	}
}

// At every width around the one where they stop fitting, a changed toolbar shows at once what a
// new one would.
settle_toolbar_matches_new :: proc(t: ^testing.T, before, after: Settle_Toolbar) {
	for width in 120 ..< 480 {
		if width % 4 != 0 do continue

		size := dui.Vec2{f32(width), 200}
		fresh_state := after
		fresh: dt.Harness
		dt.start(&fresh, settle_toolbar_app, &fresh_state, size)
		defer dt.stop(&fresh)
		dt.frame(&fresh)

		state := before
		harness: dt.Harness
		dt.start(&harness, settle_toolbar_app, &state, size)
		defer dt.stop(&harness)
		dt.frame(&harness)
		state = after
		dt.frame(&harness)

		for label in ([]string{"Open", "Save", "Share", "Export", "Print", "»"}) {
			_, wanted := commands_text(&fresh, label)
			_, shown := commands_text(&harness, label)
			testing.expectf(t, shown == wanted, "%d wide: %q shown: %v", width, label, shown)
		}
	}
}

@(test)
settle_toolbar_follows_its_items :: proc(t: ^testing.T) {
	settle_toolbar_matches_new(t, {}, {more = true})
	settle_toolbar_matches_new(t, {more = true}, {})
}

@(test)
settle_toolbar_follows_what_is_between_its_items :: proc(t: ^testing.T) {
	settle_toolbar_matches_new(t, {}, {gap = true})
	settle_toolbar_matches_new(t, {gap = true}, {})
}

@(test)
settle_width_goes_back_with_rows_out_of_view :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		width := dui.fit()
		if state.on do width.min = 260
		if dui.row(ui, {gap = 8}) {
			if dui.column(ui, {width = width, justify = .Between}) {
				for i in 0 ..< 200 {
					if dui.box(ui, {width = dui.grow(), height = dui.fixed(20), key = u64(i)}) do dui.text(ui, "Line")
				}
			}
			dui.text(ui, "Beside")
		}
	}
	state: Settle_App
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)
	dt.frame(&harness)
	before, _ := commands_text(&harness, "Beside")

	state.on = true
	dt.frame(&harness)
	dt.frame(&harness)
	state.on = false
	dt.frame(&harness)

	testing.expect(t, dui.culled_count(&harness.ui) > 100, "most rows are skipped")
	after, _ := commands_text(&harness, "Beside")
	testing.expect_value(t, after.x, before.x)
}

@(test)
settle_animation_in_a_memo_ends_beside_another :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		width: f32 = 40
		if state.on do width = 100
		if dui.column(ui, {gap = 4}) {
			dui.leaf(ui, {width = dui.fixed(dui.tween_f32(ui, width)), height = dui.fixed(10), fill = {1, 0, 0, 255}})
			if dui.memo(ui, u64(state.on) + 1) {
				dui.leaf(ui, {width = dui.fixed(dui.tween_f32(ui, width)), height = dui.fixed(10), fill = {2, 0, 0, 255}})
			}
		}
	}
	state: Settle_App
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)
	harness.ui.styles.motion = 1

	state.on = true
	dt.frame(&harness)
	dt.advance(&harness, 2)

	bars := 0
	for command in harness.out.commands {
		if command.kind != .Rect do continue

		bars += 1
		testing.expect_value(t, command.rect.w, 100)
	}
	testing.expect_value(t, bars, 2)
}

@(test)
settle_combobox_leaves_the_page_where_it_is :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_App)(data)
		if dui.scroll(ui, {width = dui.grow(), height = dui.fixed(120), role = .Scroll_Area, label = "Page"}) {
			dui.text(ui, "Page top")
			dui.combobox(ui, &state.query, &state.picked, FRUITS[:], {label = "Fruit"})
			for i in 0 ..< 40 do dui.text(ui, fmt.tprint("Line", i), {key = u64(i)})
		}
	}
	state := Settle_App {
		picked = -1,
	}
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	dt.click_on(&harness, .Combobox, "Fruit")
	dt.advance(&harness, 1)
	before, _ := commands_text(&harness, "Page top")
	for _ in 0 ..< 4 do dt.key(&harness, .Down)
	dt.advance(&harness, 1)

	after, shown := commands_text(&harness, "Page top")
	testing.expect(t, shown, "the page scrolled away behind the open list")
	testing.expect_value(t, after.y, before.y)
}

settle_expect_still :: proc(t: ^testing.T, harness: ^dt.Harness, loc := #caller_location) {
	before := make([]dui.Command, len(harness.out.commands), context.temp_allocator)
	copy(before, harness.out.commands)
	runs := harness.runs
	dt.frame(harness)
	testing.expect_value(t, harness.runs - runs, 1, loc)
	testing.expect_value(t, len(harness.out.commands), len(before), loc)
	if len(harness.out.commands) != len(before) do return

	for command, i in harness.out.commands {
		same := command.kind == before[i].kind && command.rect == before[i].rect
		testing.expectf(t, same, "%v at %v moves to %v for nothing", command.kind, before[i].rect, command.rect, loc = loc)
	}
}

@(test)
settle_slider_held_as_the_window_resizes :: proc(t: ^testing.T) {
	Values :: struct {
		one, low, high: f32,
	}
	app :: proc(ui: ^dui.UI, data: rawptr) {
		values := (^Values)(data)
		dui.slider(ui, &values.one, {label = "Volume", width = dui.grow()})
		dui.range_slider(ui, &values.low, &values.high, {width = dui.grow()})
	}
	for role_at in ([]f32{0.02, 0.06}) {
		values := Values {
			low  = 0.2,
			high = 0.8,
		}
		harness: dt.Harness
		dt.start(&harness, app, &values, {400, 300})
		defer dt.stop(&harness)

		at := dui.Vec2{200, 300 * role_at}
		dui.input_pointer_move(&harness.ui, at)
		dt.frame(&harness)
		dui.input_pointer_button(&harness.ui, .Left, true, at)
		dt.frame(&harness)
		harness.size = {600, 300}
		dt.frame(&harness)
		settle_expect_still(t, &harness)
	}
}

@(test)
settle_table_first_shown :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		shown := (^bool)(data)
		@(static) state: dui.Table_State
		@(static) keys := []u64{1, 2, 3}
		if !shown^ do return

		@(static) columns := []dui.Column{{label = "Name", width = 60}, {label = "Size", width = 13}}
		if dui.table(ui, &state, columns, {keys = keys}) {
			for row in dui.table_rows(ui) {
				if dui.table_row(ui, row) {
					for column in dui.table_columns(ui) do if dui.table_cell(ui, column, "cell") {}
				}
			}
		}
	}
	shown := false
	harness: dt.Harness
	dt.start(&harness, app, &shown, {420, 360})
	defer dt.stop(&harness)

	shown = true
	dt.frame(&harness)
	settle_expect_still(t, &harness)
}

@(test)
settle_popup_closes_the_one_before :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		open := (^[2]bool)(data)
		for &shown, i in open {
			if !shown do continue

			dui.scope(ui, i + 1)
			if dui.layer(ui, {dismissable = true, menu = true}) do dui.text(ui, fmt.tprint("Popup", i))
			if dui.layer_dismissed(ui, ui.last_id) do shown = false
		}
	}
	open := [2]bool{true, false}
	harness: dt.Harness
	dt.start(&harness, app, &open)
	defer dt.stop(&harness)

	open[1] = true
	dt.frame(&harness)
	testing.expect_value(t, open, [2]bool{false, true})
	settle_expect_still(t, &harness)
}

Settle_Timer_App :: struct {
	text:   strings.Builder,
	due_at: f64,
}

@(test)
settle_ignores_caret_blink_and_remeasure :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^Settle_Timer_App)(data)
		dui.field(ui, &state.text, {label = "Name"})
		if dui.scroll(ui, {width = dui.grow(), height = dui.fixed(100)}) {
			for i in 0 ..< 200 {
				if dui.column(ui, {key = u64(i), width = dui.grow()}) do dui.text(ui, "Row")
			}
		}
		if state.due_at > ui.time do dui.wake(ui, state.due_at)
	}
	state: Settle_Timer_App
	defer strings.builder_destroy(&state.text)
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)

	dt.click(&harness, dt.center(dt.find(&harness, .Text_Field, "Name")))
	dt.advance(&harness, 2)
	testing.expect(t, harness.ui.wake_at > 0, "the caret goes on blinking")
	testing.expect_value(t, harness.ui.awaited_at, 0)

	// Due after the blink, which is what wakes the UI first.
	state.due_at = harness.time + 5
	dt.frame(&harness)
	testing.expect(t, harness.ui.wake_at < state.due_at, "the blink comes sooner")
	testing.expect(t, harness.ui.awaited_at >= state.due_at, "the app's timer is waited for")
}
