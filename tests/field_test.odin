package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Field_App :: struct {
	name:      strings.Builder,
	notes:     strings.Builder,
	submitted: int,
	max:       int,
}

field_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Field_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		name_field := dui.field(
			ui,
			&state.name,
			{
				label = "Name",
				placeholder = "Your name",
				max_len = state.max,
				width = dui.fixed(300),
			},
		)
		if name_field.submitted {
			state.submitted += 1
		}
		dui.text_area(ui, &state.notes, {label = "Notes", rows = 4, width = dui.fixed(300)})
	}
}

@(private)
field_setup :: proc(harness: ^dt.Harness, state: ^Field_App) {
	state.name = strings.builder_make()
	state.notes = strings.builder_make()
	dt.start(harness, field_app, state)
}

@(private)
field_teardown :: proc(harness: ^dt.Harness, state: ^Field_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.name)
	strings.builder_destroy(&state.notes)
}

sel :: proc(harness: ^dt.Harness, role: dui.Role, label: string) -> (int, int) {
	node := dt.find(harness, role, label)
	return int(node.sel_start), int(node.sel_end)
}

@(test)
field_typing_and_caret :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	testing.expect_value(t, dt.focused(&harness).label, "Name")

	dt.type(&harness, "hello world")
	testing.expect_value(t, strings.to_string(state.name), "hello world")
	testing.expect_value(t, dt.find(&harness, .Text_Field, "Name").value, "hello world")

	dt.key(&harness, .Left, {.Alt})
	sel_start, sel_end := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 6)

	dt.type(&harness, "big ")
	testing.expect_value(t, strings.to_string(state.name), "hello big world")

	dt.key(&harness, .Left, {.Cmd})
	dt.key(&harness, .Right, {.Alt, .Shift})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 5)

	dt.type(&harness, "HELLO")
	testing.expect_value(t, strings.to_string(state.name), "HELLO big world")

	dt.key(&harness, .Backspace, {.Alt})
	testing.expect_value(t, strings.to_string(state.name), " big world")

	dt.key(&harness, .End)
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.name), " big worl")

	dt.key(&harness, .Backspace, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "")

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.submitted, 1)
}

@(test)
field_graphemes :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.paste_text(&harness, "a👍🏽b")
	dt.key(&harness, .Left)
	dt.key(&harness, .Left)
	sel_start, _ := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 1)

	dt.key(&harness, .Delete)
	testing.expect_value(t, strings.to_string(state.name), "ab")

	dt.paste_text(&harness, "é")
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.name), "ab")
}

@(test)
field_undo_redo_clipboard :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "one")
	harness.time += 2
	dt.type(&harness, " two")
	testing.expect_value(t, strings.to_string(state.name), "one two")

	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "one")

	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "")

	dt.key(&harness, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(state.name), "one")

	dt.key(&harness, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(state.name), "one two")

	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "one two")

	dt.key(&harness, .X, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "")

	dt.key(&harness, .V, {.Cmd})
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "one twoone two")

	dt.set_clipboard(&harness, "line1\nline2")
	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.name), "line1 line2")
}

@(test)
field_mouse_selection :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "alpha beta gamma")
	text_node := dt.find(&harness, .Text_Field, "Name")
	text_x := text_node.rect.x + 10
	text_y := text_node.rect.y + text_node.rect.h / 2
	dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 2.2, text_y})
	sel_start, sel_end := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 2)
	testing.expect_value(t, sel_end, 2)

	dt.double_click(&harness, {text_x + FAKE_CHAR_WIDTH * 7.5, text_y})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 10)

	dt.triple_click(&harness, {text_x + FAKE_CHAR_WIDTH * 7.5, text_y})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 16)

	// Dragging inside a selection moves the text, so collapse it first.
	harness.time += 1
	dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 10, text_y})
	harness.time += 1
	dt.drag(
		&harness,
		{text_x + FAKE_CHAR_WIDTH * 1, text_y},
		{text_x + FAKE_CHAR_WIDTH * 4, text_y},
	)
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 1)
	testing.expect_value(t, sel_end, 4)

	dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 10, text_y})
	harness.ui.mods = {.Shift}
	dt.click(&harness, {text_x + FAKE_CHAR_WIDTH * 14, text_y})
	harness.ui.mods = {}
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 10)
	testing.expect_value(t, sel_end, 14)
}

@(test)
field_ime_compose :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "x")
	dt.compose(&harness, "に", 3)
	testing.expect_value(t, strings.to_string(state.name), "x")
	testing.expect(t, harness.out.ime.active, "ime active")

	dt.compose(&harness, "にほ", 6)
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.name), "x")

	dt.paste_text(&harness, "日本")
	testing.expect_value(t, strings.to_string(state.name), "x日本")

	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.name), "x日")
}

@(test)
field_max_len_and_tab :: proc(t: ^testing.T) {
	state: Field_App
	state.max = 4
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "abcdefg")
	testing.expect_value(t, strings.to_string(state.name), "abcd")

	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Notes")

	dt.key(&harness, .Tab, {.Shift})
	testing.expect_value(t, dt.focused(&harness).label, "Name")

	sel_start, sel_end := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 4)
}

@(test)
textarea_lines_and_goal_column :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Notes")
	dt.type(&harness, "first line")
	dt.key(&harness, .Enter)
	dt.type(&harness, "ab")
	dt.key(&harness, .Enter)
	dt.type(&harness, "third line")
	testing.expect_value(t, strings.to_string(state.notes), "first line\nab\nthird line")

	dt.key(&harness, .Up)
	sel_start, _ := sel(&harness, .Text_Area, "Notes")
	testing.expect_value(t, sel_start, 13)

	dt.key(&harness, .Up)
	sel_start, _ = sel(&harness, .Text_Area, "Notes")
	testing.expect_value(t, sel_start, 10)

	dt.key(&harness, .Down)
	dt.key(&harness, .Down)
	sel_start, _ = sel(&harness, .Text_Area, "Notes")
	testing.expect_value(t, sel_start, 24)

	dt.key(&harness, .Up, {.Cmd})
	sel_start, _ = sel(&harness, .Text_Area, "Notes")
	testing.expect_value(t, sel_start, 0)

	dt.key(&harness, .K, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.notes), "\nab\nthird line")
}

@(test)
textarea_soft_wrap :: proc(t: ^testing.T) {
	state: Field_App
	harness: dt.Harness
	field_setup(&harness, &state)
	defer field_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Notes")
	long_text := "aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj kkkk llll"
	dt.paste_text(&harness, long_text)
	dt.key(&harness, .Up, {.Cmd})
	dt.key(&harness, .Right, {.Cmd})
	sel_start, _ := sel(&harness, .Text_Area, "Notes")
	testing.expect(
		t,
		sel_start > 0 && sel_start < len(long_text),
		"cmd+right stops at the visual line end",
	)
	testing.expect_value(t, sel_start % 5, 4)
}
