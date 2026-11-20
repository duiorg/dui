package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Field_App :: struct {
	name:      strings.Builder,
	notes:     strings.Builder,
	submitted: int,
	max:       int,
}

field_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Field_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		if doui.field(ui, &s.name, {label = "Name", placeholder = "Your name", max_len = s.max, width = doui.fixed(300)}).submitted do s.submitted += 1
		doui.text_area(ui, &s.notes, {label = "Notes", rows = 4, width = doui.fixed(300)})
	}
}

@(private)
field_setup :: proc(h: ^dt.Harness, s: ^Field_App) {
	s.name = strings.builder_make()
	s.notes = strings.builder_make()
	dt.start(h, field_app, s)
}

@(private)
field_teardown :: proc(h: ^dt.Harness, s: ^Field_App) {
	dt.stop(h)
	strings.builder_destroy(&s.name)
	strings.builder_destroy(&s.notes)
}

@(private)
sel :: proc(h: ^dt.Harness, role: doui.Role, label: string) -> (int, int) {
	n := dt.find(h, role, label)
	return int(n.sel_start), int(n.sel_end)
}

@(test)
field_typing_and_caret :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	testing.expect_value(t, dt.focused(&h).label, "Name")
	dt.type(&h, "hello world")
	testing.expect_value(t, strings.to_string(s.name), "hello world")
	testing.expect_value(t, dt.find(&h, .Text_Field, "Name").value, "hello world")
	dt.key(&h, .Left, {.Alt})
	a, b := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 6)
	dt.type(&h, "big ")
	testing.expect_value(t, strings.to_string(s.name), "hello big world")
	dt.key(&h, .Left, {.Cmd})
	dt.key(&h, .Right, {.Alt, .Shift})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	testing.expect_value(t, b, 5)
	dt.type(&h, "HELLO")
	testing.expect_value(t, strings.to_string(s.name), "HELLO big world")
	dt.key(&h, .Backspace, {.Alt})
	testing.expect_value(t, strings.to_string(s.name), " big world")
	dt.key(&h, .End)
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.name), " big worl")
	dt.key(&h, .Backspace, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "")
	dt.key(&h, .Enter)
	testing.expect_value(t, s.submitted, 1)
}

@(test)
field_graphemes :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.paste_text(&h, "a👍🏽b")
	dt.key(&h, .Left)
	dt.key(&h, .Left)
	a, _ := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 1)
	dt.key(&h, .Delete)
	testing.expect_value(t, strings.to_string(s.name), "ab")
	dt.paste_text(&h, "é")
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.name), "ab")
}

@(test)
field_undo_redo_clipboard :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "one")
	h.time += 2
	dt.type(&h, " two")
	testing.expect_value(t, strings.to_string(s.name), "one two")
	dt.key(&h, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "one")
	dt.key(&h, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "")
	dt.key(&h, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(s.name), "one")
	dt.key(&h, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(s.name), "one two")
	dt.key(&h, .A, {.Cmd})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "one two")
	dt.key(&h, .X, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "")
	dt.key(&h, .V, {.Cmd})
	dt.key(&h, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "one twoone two")
	dt.set_clipboard(&h, "line1\nline2")
	dt.key(&h, .A, {.Cmd})
	dt.key(&h, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(s.name), "line1 line2")
}

@(test)
field_mouse_selection :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "alpha beta gamma")
	n := dt.find(&h, .Text_Field, "Name")
	cw: f32 = 14 * 0.6
	x0 := n.rect.x + 10
	y := n.rect.y + n.rect.h / 2
	dt.click(&h, {x0 + cw * 2.2, y})
	a, b := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 2)
	testing.expect_value(t, b, 2)
	dt.double_click(&h, {x0 + cw * 7.5, y})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 10)
	dt.triple_click(&h, {x0 + cw * 7.5, y})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	testing.expect_value(t, b, 16)
	dt.drag(&h, {x0 + cw * 1, y}, {x0 + cw * 4, y})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 1)
	testing.expect_value(t, b, 4)
	dt.click(&h, {x0 + cw * 10, y})
	h.ui.mods = {.Shift}
	dt.click(&h, {x0 + cw * 14, y})
	h.ui.mods = {}
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 10)
	testing.expect_value(t, b, 14)
}

@(test)
field_ime_compose :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "x")
	dt.compose(&h, "に", 3)
	testing.expect_value(t, strings.to_string(s.name), "x")
	testing.expect(t, h.out.ime.active, "ime active")
	dt.compose(&h, "にほ", 6)
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.name), "x")
	dt.paste_text(&h, "日本")
	testing.expect_value(t, strings.to_string(s.name), "x日本")
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.name), "x日")
}

@(test)
field_max_len_and_tab :: proc(t: ^testing.T) {
	s: Field_App
	s.max = 4
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "abcdefg")
	testing.expect_value(t, strings.to_string(s.name), "abcd")
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "Notes")
	dt.key(&h, .Tab, {.Shift})
	testing.expect_value(t, dt.focused(&h).label, "Name")
	a, b := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	testing.expect_value(t, b, 4)
}

@(test)
textarea_lines_and_goal_column :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Area, "Notes")
	dt.type(&h, "first line")
	dt.key(&h, .Enter)
	dt.type(&h, "ab")
	dt.key(&h, .Enter)
	dt.type(&h, "third line")
	testing.expect_value(t, strings.to_string(s.notes), "first line\nab\nthird line")
	dt.key(&h, .Up)
	a, _ := sel(&h, .Text_Area, "Notes")
	testing.expect_value(t, a, 13)
	dt.key(&h, .Up)
	a, _ = sel(&h, .Text_Area, "Notes")
	testing.expect_value(t, a, 10)
	dt.key(&h, .Down)
	dt.key(&h, .Down)
	a, _ = sel(&h, .Text_Area, "Notes")
	testing.expect_value(t, a, 24)
	dt.key(&h, .Up, {.Cmd})
	a, _ = sel(&h, .Text_Area, "Notes")
	testing.expect_value(t, a, 0)
	dt.key(&h, .K, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.notes), "\nab\nthird line")
}

@(test)
textarea_soft_wrap :: proc(t: ^testing.T) {
	s: Field_App
	h: dt.Harness
	field_setup(&h, &s)
	defer field_teardown(&h, &s)
	dt.click_on(&h, .Text_Area, "Notes")
	long := "aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj kkkk llll"
	dt.paste_text(&h, long)
	dt.key(&h, .Up, {.Cmd})
	dt.key(&h, .Right, {.Cmd})
	a, _ := sel(&h, .Text_Area, "Notes")
	testing.expect(t, a > 0 && a < len(long), "cmd+right stops at the visual line end")
	testing.expect_value(t, a % 5, 4)
}
