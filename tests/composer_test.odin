package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Composer_App :: struct {
	text:  strings.Builder,
	sent:  int,
	value: string,
	id:    dui.Id,
}

composer_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Composer_App)(data)
	if dui.column(ui, {padding = dui.all(20)}) {
		focused := state.id != 0 && ui.focus == state.id
		if focused && !dui.composing(ui) && dui.key_pressed(ui, .Enter) {
			state.sent += 1
			delete(state.value)
			state.value = strings.clone(strings.to_string(state.text))
			strings.builder_reset(&state.text)
		}
		state.id =
			dui.text_area(ui, &state.text, {label = "Message", rows = 2, max_rows = 4, width = dui.fixed(300)}).id
	}
}

@(test)
text_area_grows_to_max_rows :: proc(t: ^testing.T) {
	state: Composer_App
	state.text = strings.builder_make()
	harness: dt.Harness
	dt.start(&harness, composer_app, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.text)
		delete(state.value)
	}

	two := dt.find(&harness, .Text_Area, "Message").rect.h
	dt.click_on(&harness, .Text_Area, "Message")
	dt.type(&harness, "a")
	dt.key(&harness, .Enter, {.Shift})
	dt.type(&harness, "b")
	dt.key(&harness, .Enter, {.Shift})
	dt.type(&harness, "c")
	three := dt.find(&harness, .Text_Area, "Message").rect.h
	testing.expectf(t, three > two, "three lines should be taller than two: %v vs %v", three, two)

	for _ in 0 ..< 5 {
		dt.key(&harness, .Enter, {.Shift})
		dt.type(&harness, "x")
	}
	tall := dt.find(&harness, .Text_Area, "Message").rect.h
	line_h := three - two
	testing.expectf(
		t,
		abs(tall - (two + 2 * line_h)) < 0.5,
		"stops at four rows: %v, two rows %v",
		tall,
		two,
	)
	testing.expect_value(t, state.sent, 0)

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.sent, 1)
	testing.expect_value(t, state.value, "a\nb\nc\nx\nx\nx\nx\nx")
	testing.expect_value(t, dt.find(&harness, .Text_Area, "Message").rect.h, two)
}

@(test)
enter_waits_for_composition :: proc(t: ^testing.T) {
	state: Composer_App
	state.text = strings.builder_make()
	harness: dt.Harness
	dt.start(&harness, composer_app, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.text)
		delete(state.value)
	}

	dt.click_on(&harness, .Text_Area, "Message")
	dt.compose(&harness, "にほ", 2)
	dt.compose(&harness, "日本", 2)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.sent, 0)
	// The IME commits the marked text after the Enter it consumed; that commit is not doubled.
	dt.paste_text(&harness, "日本")
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.sent, 1)
	testing.expect_value(t, state.value, "日本")
}
