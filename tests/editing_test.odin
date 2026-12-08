package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"
import "core:unicode/utf8"

Ed_App :: struct {
	line:      strings.Builder,
	area:      strings.Builder,
	secret:    strings.Builder,
	max:       int,
	read_only: bool,
}

ed_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Ed_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.field(
			ui,
			&state.line,
			{
				label = "Line",
				max_len = state.max,
				width = dui.fixed(300),
				read_only = state.read_only,
			},
		)
		dui.text_area(
			ui,
			&state.area,
			{label = "Area", rows = 4, width = dui.fixed(300), read_only = state.read_only},
		)
		dui.field(ui, &state.secret, {label = "Secret", password = true, width = dui.fixed(300)})
	}
}

ed_start :: proc(harness: ^dt.Harness, state: ^Ed_App, platform := dui.Platform.Mac) {
	state.line = strings.builder_make()
	state.area = strings.builder_make()
	state.secret = strings.builder_make()
	dt.start(harness, ed_app, state, platform = platform)
}

ed_stop :: proc(harness: ^dt.Harness, state: ^Ed_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.line)
	strings.builder_destroy(&state.area)
	strings.builder_destroy(&state.secret)
}

ed_sel :: proc(harness: ^dt.Harness, role: dui.Role, label: string) -> (int, int) {
	node := dt.find(harness, role, label)
	return int(node.sel_start), int(node.sel_end)
}

@(test)
end_stays_on_wrapped_line :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.type(&harness, strings.repeat("a", 50, context.temp_allocator))
	dt.key(&harness, .Up, {.Cmd})
	dt.key(&harness, .Right, {.Cmd})
	_, end := ed_sel(&harness, .Text_Area, "Area")
	dt.key(&harness, .Left, {.Cmd, .Shift})
	lo, hi := ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(
		t,
		lo == 0 && hi == end && end > 0,
		"long word: got %v..%v, End at %v",
		lo,
		hi,
		end,
	)

	strings.builder_reset(&state.area)
	dt.frame(&harness)
	dt.type(&harness, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaa-bbbbbbbbbbbb")
	dt.key(&harness, .Up, {.Cmd})
	dt.key(&harness, .Right, {.Cmd})
	dt.key(&harness, .Left, {.Cmd, .Shift})
	lo, hi = ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 30, "after hyphen: got %v..%v", lo, hi)

	area := dt.find(&harness, .Text_Area, "Area")
	dt.click(&harness, {area.rect.x + area.rect.w - 14, area.rect.y + 12})
	dt.key(&harness, .Home, {.Shift})
	lo, hi = ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 30, "click past the line end: got %v..%v", lo, hi)
}

@(test)
read_only_blocks_undo :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "hello")
	state.read_only = true
	dt.frame(&harness)
	dt.key(&harness, .Z, {.Cmd})
	dt.key(&harness, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(state.line), "hello")
}

@(test)
max_len_counts_utf16_units :: proc(t: ^testing.T) {
	state: Ed_App
	state.max = 3
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "éééé")
	testing.expect_value(t, strings.to_string(state.line), "ééé")

	strings.builder_reset(&state.line)
	dt.frame(&harness)
	dt.paste_text(&harness, "ab👍🏽c")
	testing.expect_value(t, strings.to_string(state.line), "ab")

	strings.builder_reset(&state.line)
	state.max = 6
	dt.frame(&harness)
	dt.paste_text(&harness, "ab👍🏽c")
	testing.expect_value(t, strings.to_string(state.line), "ab👍🏽")

	strings.builder_reset(&state.line)
	state.max = 5
	dt.frame(&harness)
	dt.paste_text(&harness, "a👍🏽")
	testing.expect_value(t, strings.to_string(state.line), "a👍🏽")
	dt.paste_text(&harness, "b")
	testing.expect_value(t, strings.to_string(state.line), "a👍🏽")
}

@(test)
field_caps_a_huge_paste :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	huge := strings.repeat("é👍x\n", dui.FIELD_MAX_LEN, context.temp_allocator)
	dt.click_on(&harness, .Text_Field, "Line")
	dt.paste_text(&harness, huge)
	// "é👍x " is 5 UTF-16 units, and 32767 = 5 × 6553 + 2: an é fits after them, the 👍 doesn't.
	want := strings.concatenate(
		{strings.repeat("é👍x ", 6553, context.temp_allocator), "é"},
		context.temp_allocator,
	)
	testing.expect_value(t, strings.to_string(state.line), want)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.paste_text(&harness, huge)
	testing.expect_value(t, strings.to_string(state.area), huge)

	strings.builder_reset(&state.line)
	state.max = -1
	dt.frame(&harness)
	dt.click_on(&harness, .Text_Field, "Line")
	dt.paste_text(&harness, huge)
	testing.expect_value(t, len(strings.to_string(state.line)), len(huge))
}

@(test)
accented_typing_is_one_undo_step :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "harnesséllo")
	dt.key(&harness, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(state.line), "")
}

@(test)
paste_normalizes_line_endings :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.set_clipboard(&harness, "a\r\nb\rc")
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.line), "a b c")

	dt.click_on(&harness, .Text_Area, "Area")
	dt.key(&harness, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(state.area), "a\nb\nc")
}

@(test)
drag_past_text_selects_to_edges :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Area")
	dt.type(&harness, "one\ntwo")
	area := dt.find(&harness, .Text_Area, "Area")
	dt.drag(
		&harness,
		{area.rect.x + 12, area.rect.y + 10},
		{area.rect.x + 12, area.rect.y + area.rect.h - 4},
	)
	lo, hi := ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 7, "below the last line: got %v..%v", lo, hi)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "hello world")
	line := dt.find(&harness, .Text_Field, "Line")
	dt.drag(
		&harness,
		{line.rect.x + 30, line.rect.y + 10},
		{line.rect.x + 30, line.rect.y + line.rect.h + 20},
	)
	lo, hi = ed_sel(&harness, .Text_Field, "Line")
	testing.expectf(t, hi == 11 && lo > 0, "below a single line field: got %v..%v", lo, hi)
}

@(test)
ctrl_right_follows_platform :: proc(t: ^testing.T) {
	for platform in ([]dui.Platform{.Windows, .Linux}) {
		state: Ed_App
		harness: dt.Harness
		ed_start(&harness, &state, platform)
		dt.click_on(&harness, .Text_Field, "Line")
		dt.type(&harness, "foo bar baz")
		dt.key(&harness, .Home)
		dt.key(&harness, .Right, {.Ctrl})
		lo, _ := ed_sel(&harness, .Text_Field, "Line")
		want := 3
		if platform == .Windows do want = 4
		testing.expectf(t, lo == want, "%v: Ctrl+Right landed at %v, want %v", platform, lo, want)

		dt.key(&harness, .Delete, {.Ctrl})
		testing.expect_value(t, strings.to_string(state.line), "foo baz")
		ed_stop(&harness, &state)
	}
}

@(test)
password_moves_by_whole_text :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Secret")
	dt.type(&harness, "hunter two")
	dt.key(&harness, .Left, {.Alt})
	lo, _ := ed_sel(&harness, .Password_Field, "Secret")
	testing.expect_value(t, lo, 0)

	dt.key(&harness, .Right, {.Alt, .Shift})
	hi: int
	lo, hi = ed_sel(&harness, .Password_Field, "Secret")
	testing.expectf(t, lo == 0 && hi == 10, "Alt+Shift+Right: got %v..%v", lo, hi)

	secret := dt.find(&harness, .Password_Field, "Secret")
	harness.time += 1
	dt.double_click(&harness, {secret.rect.x + 14, secret.rect.y + secret.rect.h / 2})
	lo, hi = ed_sel(&harness, .Password_Field, "Secret")
	testing.expectf(t, lo == 0 && hi == 10, "double-click: got %v..%v", lo, hi)
}

@(test)
platform_edit_shortcuts :: proc(t: ^testing.T) {
	{
		state: Ed_App
		harness: dt.Harness
		ed_start(&harness, &state)
		dt.click_on(&harness, .Text_Field, "Line")
		dt.type(&harness, "hello world")
		dt.key(&harness, .Left, {.Alt})
		dt.key(&harness, .Delete, {.Cmd})
		testing.expect_value(t, strings.to_string(state.line), "hello ")

		dt.key(&harness, .A, {.Ctrl, .Shift})
		lo, hi := ed_sel(&harness, .Text_Field, "Line")
		testing.expectf(t, lo == 0 && hi == 6, "Ctrl+Shift+A: got %v..%v", lo, hi)
		dt.key(&harness, .F, {.Ctrl})
		dt.key(&harness, .Home)
		dt.key(&harness, .F, {.Ctrl, .Shift})
		dt.key(&harness, .F, {.Ctrl, .Shift})
		lo, hi = ed_sel(&harness, .Text_Field, "Line")
		testing.expectf(t, lo == 0 && hi == 2, "Ctrl+Shift+F: got %v..%v", lo, hi)
		ed_stop(&harness, &state)
	}
	{
		state: Ed_App
		harness: dt.Harness
		ed_start(&harness, &state, .Windows)
		dt.click_on(&harness, .Text_Field, "Line")
		dt.type(&harness, "hello world")
		dt.key(&harness, .Left, {.Ctrl, .Shift})
		dt.key(&harness, .Insert, {.Ctrl})
		testing.expect_value(t, dt.clipboard(&harness), "world")
		dt.key(&harness, .Delete, {.Shift})
		testing.expect_value(t, strings.to_string(state.line), "hello ")
		dt.key(&harness, .Insert, {.Shift})
		dt.key(&harness, .Insert, {.Shift})
		testing.expect_value(t, strings.to_string(state.line), "hello worldworld")
		ed_stop(&harness, &state)
	}
}

@(test)
shift_click_after_double_click_extends_by_word :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "alpha beta gamma")
	line := dt.find(&harness, .Text_Field, "Line")
	y := line.rect.y + line.rect.h / 2
	harness.time += 1
	dt.double_click(&harness, {line.rect.x + 10 + FAKE_CHAR_WIDTH * 7.5, y})
	harness.time += 1
	harness.ui.mods = {.Shift}
	dt.click(&harness, {line.rect.x + 10 + FAKE_CHAR_WIDTH * 12.5, y})
	harness.ui.mods = {}
	lo, hi := ed_sel(&harness, .Text_Field, "Line")
	testing.expectf(t, lo == 6 && hi == 16, "got %v..%v", lo, hi)
}

@(test)
caret_snaps_to_character_after_app_edit :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Line")
	dt.type(&harness, "abc")
	dt.key(&harness, .Left)
	strings.builder_reset(&state.line)
	strings.write_string(&state.line, "日")
	dt.frame(&harness)
	dt.type(&harness, "z")
	text := strings.to_string(state.line)
	testing.expectf(t, utf8.valid_string(text), "invalid UTF-8: %q", text)
	testing.expect_value(t, text, "z日")
}

@(test)
text_area_scrollbar_drags :: proc(t: ^testing.T) {
	state: Ed_App
	harness: dt.Harness
	ed_start(&harness, &state)
	defer ed_stop(&harness, &state)

	dt.click_on(&harness, .Text_Area, "Area")
	for _ in 0 ..< 20 {
		dt.type(&harness, "line")
		dt.key(&harness, .Enter)
	}
	end := len(strings.to_string(state.area))

	area := dt.find(&harness, .Text_Area, "Area")
	bar_x := area.rect.x + area.rect.w - 5
	dt.drag(&harness, {bar_x, area.rect.y + area.rect.h - 10}, {bar_x, area.rect.y - 200})
	lo, hi := ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(
		t,
		lo == end && hi == end,
		"dragging the bar moved the caret to %v..%v",
		lo,
		hi,
	)

	harness.time += 1
	dt.click(&harness, {area.rect.x + 14, area.rect.y + 12})
	lo, _ = ed_sel(&harness, .Text_Area, "Area")
	testing.expectf(
		t,
		lo < 5,
		"after scrolling to the top a click should land on the first line, got %v",
		lo,
	)
}
