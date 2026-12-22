package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

Big_App :: struct {
	text:   strings.Builder,
	mirror: bool,
}

@(private = "file")
BIG_ID :: dui.Id(0xb16)

@(private = "file")
big_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Big_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.text_area(ui, &state.text, {label = "Big", rows = 10, width = dui.fixed(400), id = BIG_ID})
		if state.mirror {
			dui.text_area(ui, &state.text, {label = "Mirror", rows = 3, width = dui.fixed(200)})
		}
	}
}

@(private = "file")
big_start :: proc(harness: ^dt.Harness, state: ^Big_App, lines: int) {
	for i in 0 ..< lines {
		fmt.sbprintf(&state.text, "row %d\n", i)
	}
	dt.start(harness, big_app, state)
	dt.click_on(harness, .Text_Area, "Big")
}

@(private = "file")
big_stop :: proc(harness: ^dt.Harness, state: ^Big_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.text)
}

@(private = "file")
draws :: proc(harness: ^dt.Harness, text: string) -> bool {
	for command in harness.ui.commands {
		if command.kind == .Text && command.text == text do return true
	}
	return false
}

@(test)
big_text_edit_shapes_only_what_shows :: proc(t: ^testing.T) {
	state: Big_App
	harness: dt.Harness
	big_start(&harness, &state, 100_000)
	defer big_stop(&harness, &state)

	places := []dui.Key{.Up, .Down}
	for key in places {
		dt.key(&harness, key, {.Cmd})
		for _ in 0 ..< dui.SHAPE_MAX_AGE + 2 do dt.type(&harness, "x")

		testing.expect(t, len(harness.ui.shapes) < 100)
		testing.expect(t, len(harness.ui.commands) < 100)
	}

	text := strings.to_string(state.text)
	testing.expect(t, strings.has_prefix(text, "xxxxrow 0\nrow 1\n"))
	testing.expect(t, strings.has_suffix(text, "row 99999\nxxxx"))
	testing.expect(t, draws(&harness, "row 99999"))
	testing.expect(t, draws(&harness, "xxxx"))
	testing.expect(t, !draws(&harness, "row 1"))

	dt.key(&harness, .Up, {.Cmd})
	testing.expect(t, draws(&harness, "xxxxrow 0"))
	testing.expect(t, draws(&harness, "row 9"))
	testing.expect(t, !draws(&harness, "row 99999"))
}

@(test)
big_text_select_all_draws_only_what_shows :: proc(t: ^testing.T) {
	state: Big_App
	harness: dt.Harness
	big_start(&harness, &state, 20_000)
	defer big_stop(&harness, &state)

	dt.key(&harness, .A, {.Cmd})
	testing.expect(t, len(harness.ui.commands) < 100)

	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.text), "")
	dt.key(&harness, .Z, {.Cmd})
	testing.expect(t, strings.has_suffix(strings.to_string(state.text), "row 19999\n"))
}

// The app puts back what it changed, so the history still leads to the text and undo goes on.
@(test)
undo_survives_a_text_changed_and_put_back :: proc(t: ^testing.T) {
	state: Big_App
	harness: dt.Harness
	big_start(&harness, &state, 3)
	defer big_stop(&harness, &state)

	dt.key(&harness, .Down, {.Cmd})
	dt.type(&harness, "end")
	append(&state.text.buf, "!")
	dt.frame(&harness)
	pop(&state.text.buf)
	dt.frame(&harness)

	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.text), "row 0\nrow 1\nrow 2\n")

	dt.key(&harness, .Z, {.Cmd, .Shift})
	append(&state.text.buf, "!")
	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.text), "row 0\nrow 1\nrow 2\nend!")
}

@(test)
two_areas_on_one_text_follow_each_other :: proc(t: ^testing.T) {
	state := Big_App{mirror = true}
	harness: dt.Harness
	big_start(&harness, &state, 3)
	defer big_stop(&harness, &state)

	dt.key(&harness, .Up, {.Cmd})
	dt.type(&harness, "a\nb")
	testing.expect_value(t, dt.find(&harness, .Text_Area, "Mirror").value, "a\nbrow 0\nrow 1\nrow 2\n")
	dt.click_on(&harness, .Text_Area, "Mirror")
	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "c")
	testing.expect_value(t, dt.find(&harness, .Text_Area, "Big").value, "c")
	testing.expect_value(t, len(dt.find(&harness, .Text_Area, "Big").lines), 1)
}
