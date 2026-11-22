package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Composer_App :: struct {
	text:  strings.Builder,
	sent:  int,
	value: string,
	id:    doui.Id,
}

composer_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Composer_App)(data)
	if doui.column(ui, {padding = doui.all(20)}) {
		focused := s.id != 0 && doui.focused(ui) == s.id
		if focused && !doui.composing(ui) && doui.key_pressed(ui, .Enter) {
			s.sent += 1
			delete(s.value)
			s.value = strings.clone(strings.to_string(s.text))
			strings.builder_reset(&s.text)
		}
		s.id = doui.text_area(ui, &s.text, {label = "Message", rows = 2, max_rows = 4, width = doui.fixed(300)}).id
	}
}

@(test)
text_area_grows_to_max_rows :: proc(t: ^testing.T) {
	s: Composer_App
	s.text = strings.builder_make()
	h: dt.Harness
	dt.start(&h, composer_app, &s)
	defer {
		dt.stop(&h)
		strings.builder_destroy(&s.text)
		delete(s.value)
	}

	two := dt.find(&h, .Text_Area, "Message").rect.h
	dt.click_on(&h, .Text_Area, "Message")
	dt.type(&h, "a")
	dt.key(&h, .Enter, {.Shift})
	dt.type(&h, "b")
	dt.key(&h, .Enter, {.Shift})
	dt.type(&h, "c")
	three := dt.find(&h, .Text_Area, "Message").rect.h
	testing.expectf(t, three > two, "three lines should be taller than two: %v vs %v", three, two)

	for _ in 0 ..< 5 {
		dt.key(&h, .Enter, {.Shift})
		dt.type(&h, "x")
	}
	tall := dt.find(&h, .Text_Area, "Message").rect.h
	line_h := three - two
	testing.expectf(t, abs(tall - (two + 2 * line_h)) < 0.5, "stops at four rows: %v, two rows %v", tall, two)
	testing.expect_value(t, s.sent, 0)

	dt.key(&h, .Enter)
	testing.expect_value(t, s.sent, 1)
	testing.expect_value(t, s.value, "a\nb\nc\nx\nx\nx\nx\nx")
	testing.expect_value(t, dt.find(&h, .Text_Area, "Message").rect.h, two)
}

@(test)
enter_waits_for_composition :: proc(t: ^testing.T) {
	s: Composer_App
	s.text = strings.builder_make()
	h: dt.Harness
	dt.start(&h, composer_app, &s)
	defer {
		dt.stop(&h)
		strings.builder_destroy(&s.text)
		delete(s.value)
	}

	dt.click_on(&h, .Text_Area, "Message")
	dt.compose(&h, "にほ", 2)
	dt.key(&h, .Enter)
	testing.expect_value(t, s.sent, 0)
	dt.type(&h, "日本")
	dt.key(&h, .Enter)
	testing.expect_value(t, s.sent, 1)
	testing.expect_value(t, s.value, "日本")
}
