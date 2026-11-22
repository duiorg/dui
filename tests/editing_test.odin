package doui_tests

import doui "../doui"
import dt "../doui/testing"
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

ed_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Ed_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &s.line, {label = "Line", max_len = s.max, width = doui.fixed(300), read_only = s.read_only})
		doui.text_area(ui, &s.area, {label = "Area", rows = 4, width = doui.fixed(300), read_only = s.read_only})
		doui.field(ui, &s.secret, {label = "Secret", password = true, width = doui.fixed(300)})
	}
}

ed_start :: proc(h: ^dt.Harness, s: ^Ed_App, platform := doui.Platform.Mac) {
	s.line = strings.builder_make()
	s.area = strings.builder_make()
	s.secret = strings.builder_make()
	dt.start(h, ed_app, s, platform = platform)
}

ed_stop :: proc(h: ^dt.Harness, s: ^Ed_App) {
	dt.stop(h)
	strings.builder_destroy(&s.line)
	strings.builder_destroy(&s.area)
	strings.builder_destroy(&s.secret)
}

ed_sel :: proc(h: ^dt.Harness, role: doui.Role, label: string) -> (int, int) {
	node := dt.find(h, role, label)
	return int(node.sel_start), int(node.sel_end)
}

@(test)
end_stays_on_wrapped_line :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Area, "Area")
	dt.type(&h, strings.repeat("a", 50, context.temp_allocator))
	dt.key(&h, .Up, {.Cmd})
	dt.key(&h, .End)
	_, end := ed_sel(&h, .Text_Area, "Area")
	dt.key(&h, .Home, {.Shift})
	lo, hi := ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == end && end > 0, "long word: got %v..%v, End at %v", lo, hi, end)

	strings.builder_reset(&s.area)
	dt.frame(&h)
	dt.type(&h, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaa-bbbbbbbbbbbb")
	dt.key(&h, .Up, {.Cmd})
	dt.key(&h, .Right, {.Cmd})
	dt.key(&h, .Left, {.Cmd, .Shift})
	lo, hi = ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 30, "after hyphen: got %v..%v", lo, hi)

	area := dt.find(&h, .Text_Area, "Area")
	dt.click(&h, {area.rect.x + area.rect.w - 14, area.rect.y + 12})
	dt.key(&h, .Home, {.Shift})
	lo, hi = ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 30, "click past the line end: got %v..%v", lo, hi)
}

@(test)
read_only_blocks_undo :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "hello")
	s.read_only = true
	dt.frame(&h)
	dt.key(&h, .Z, {.Cmd})
	dt.key(&h, .Z, {.Cmd, .Shift})
	testing.expect_value(t, strings.to_string(s.line), "hello")
}

@(test)
max_len_counts_characters :: proc(t: ^testing.T) {
	s: Ed_App
	s.max = 3
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "éééé")
	testing.expect_value(t, strings.to_string(s.line), "ééé")

	strings.builder_reset(&s.line)
	dt.frame(&h)
	dt.paste_text(&h, "ab👍🏽c")
	testing.expect_value(t, strings.to_string(s.line), "ab👍🏽")

	strings.builder_reset(&s.line)
	s.max = 2
	dt.frame(&h)
	dt.paste_text(&h, "a👍🏽")
	testing.expect_value(t, strings.to_string(s.line), "a👍🏽")
	dt.paste_text(&h, "b")
	testing.expect_value(t, strings.to_string(s.line), "a👍🏽")
}

@(test)
accented_typing_is_one_undo_step :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "héllo")
	dt.key(&h, .Z, {.Cmd})
	testing.expect_value(t, strings.to_string(s.line), "")
}

@(test)
paste_normalizes_line_endings :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.set_clipboard(&h, "a\r\nb\rc")
	dt.key(&h, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(s.line), "a b c")

	dt.click_on(&h, .Text_Area, "Area")
	dt.key(&h, .V, {.Cmd})
	testing.expect_value(t, strings.to_string(s.area), "a\nb\nc")
}

@(test)
drag_past_text_selects_to_edges :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Area, "Area")
	dt.type(&h, "one\ntwo")
	area := dt.find(&h, .Text_Area, "Area")
	dt.drag(&h, {area.rect.x + 12, area.rect.y + 10}, {area.rect.x + 12, area.rect.y + area.rect.h - 4})
	lo, hi := ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo == 0 && hi == 7, "below the last line: got %v..%v", lo, hi)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "hello world")
	line := dt.find(&h, .Text_Field, "Line")
	dt.drag(&h, {line.rect.x + 30, line.rect.y + 10}, {line.rect.x + 30, line.rect.y + line.rect.h + 20})
	lo, hi = ed_sel(&h, .Text_Field, "Line")
	testing.expectf(t, hi == 11 && lo > 0, "below a single line field: got %v..%v", lo, hi)
}

@(test)
ctrl_right_follows_platform :: proc(t: ^testing.T) {
	for platform in ([]doui.Platform{.Windows, .Linux}) {
		s: Ed_App
		h: dt.Harness
		ed_start(&h, &s, platform)
		dt.click_on(&h, .Text_Field, "Line")
		dt.type(&h, "foo bar baz")
		dt.key(&h, .Home)
		dt.key(&h, .Right, {.Ctrl})
		lo, _ := ed_sel(&h, .Text_Field, "Line")
		want := platform == .Windows ? 4 : 3
		testing.expectf(t, lo == want, "%v: Ctrl+Right landed at %v, want %v", platform, lo, want)

		dt.key(&h, .Delete, {.Ctrl})
		testing.expect_value(t, strings.to_string(s.line), "foo baz")
		ed_stop(&h, &s)
	}
}

@(test)
password_moves_by_whole_text :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Password_Field, "Secret")
	dt.type(&h, "hunter two")
	dt.key(&h, .Left, {.Alt})
	lo, _ := ed_sel(&h, .Password_Field, "Secret")
	testing.expect_value(t, lo, 0)

	dt.key(&h, .Right, {.Alt, .Shift})
	hi: int
	lo, hi = ed_sel(&h, .Password_Field, "Secret")
	testing.expectf(t, lo == 0 && hi == 10, "Alt+Shift+Right: got %v..%v", lo, hi)

	secret := dt.find(&h, .Password_Field, "Secret")
	h.time += 1
	dt.double_click(&h, {secret.rect.x + 14, secret.rect.y + secret.rect.h / 2})
	lo, hi = ed_sel(&h, .Password_Field, "Secret")
	testing.expectf(t, lo == 0 && hi == 10, "double-click: got %v..%v", lo, hi)
}

@(test)
platform_edit_shortcuts :: proc(t: ^testing.T) {
	{
		s: Ed_App
		h: dt.Harness
		ed_start(&h, &s)
		dt.click_on(&h, .Text_Field, "Line")
		dt.type(&h, "hello world")
		dt.key(&h, .Left, {.Alt})
		dt.key(&h, .Delete, {.Cmd})
		testing.expect_value(t, strings.to_string(s.line), "hello ")

		dt.key(&h, .A, {.Ctrl, .Shift})
		lo, hi := ed_sel(&h, .Text_Field, "Line")
		testing.expectf(t, lo == 0 && hi == 6, "Ctrl+Shift+A: got %v..%v", lo, hi)
		dt.key(&h, .F, {.Ctrl})
		dt.key(&h, .Home)
		dt.key(&h, .F, {.Ctrl, .Shift})
		dt.key(&h, .F, {.Ctrl, .Shift})
		lo, hi = ed_sel(&h, .Text_Field, "Line")
		testing.expectf(t, lo == 0 && hi == 2, "Ctrl+Shift+F: got %v..%v", lo, hi)
		ed_stop(&h, &s)
	}
	{
		s: Ed_App
		h: dt.Harness
		ed_start(&h, &s, .Windows)
		dt.click_on(&h, .Text_Field, "Line")
		dt.type(&h, "hello world")
		dt.key(&h, .Left, {.Ctrl, .Shift})
		dt.key(&h, .Insert, {.Ctrl})
		testing.expect_value(t, dt.clipboard(&h), "world")
		dt.key(&h, .Delete, {.Shift})
		testing.expect_value(t, strings.to_string(s.line), "hello ")
		dt.key(&h, .Insert, {.Shift})
		dt.key(&h, .Insert, {.Shift})
		testing.expect_value(t, strings.to_string(s.line), "hello worldworld")
		ed_stop(&h, &s)
	}
}

@(test)
shift_click_after_double_click_extends_by_word :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "alpha beta gamma")
	line := dt.find(&h, .Text_Field, "Line")
	y := line.rect.y + line.rect.h / 2
	h.time += 1
	dt.double_click(&h, {line.rect.x + 10 + FAKE_CHAR_WIDTH * 7.5, y})
	h.time += 1
	doui.input_mods(&h.ui, {.Shift})
	dt.click(&h, {line.rect.x + 10 + FAKE_CHAR_WIDTH * 12.5, y})
	doui.input_mods(&h.ui, {})
	lo, hi := ed_sel(&h, .Text_Field, "Line")
	testing.expectf(t, lo == 6 && hi == 16, "got %v..%v", lo, hi)
}

@(test)
caret_snaps_to_character_after_app_edit :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Field, "Line")
	dt.type(&h, "ab")
	strings.builder_reset(&s.line)
	strings.write_string(&s.line, "日")
	dt.frame(&h)
	dt.type(&h, "z")
	text := strings.to_string(s.line)
	testing.expectf(t, utf8.valid_string(text), "invalid UTF-8: %q", text)
	testing.expect_value(t, text, "z日")
}

@(test)
text_area_scrollbar_drags :: proc(t: ^testing.T) {
	s: Ed_App
	h: dt.Harness
	ed_start(&h, &s)
	defer ed_stop(&h, &s)

	dt.click_on(&h, .Text_Area, "Area")
	for _ in 0 ..< 20 {
		dt.type(&h, "line")
		dt.key(&h, .Enter)
	}
	end := len(strings.to_string(s.area))

	area := dt.find(&h, .Text_Area, "Area")
	bar_x := area.rect.x + area.rect.w - 5
	dt.drag(&h, {bar_x, area.rect.y + area.rect.h - 10}, {bar_x, area.rect.y - 200})
	lo, hi := ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo == end && hi == end, "dragging the bar moved the caret to %v..%v", lo, hi)

	h.time += 1
	dt.click(&h, {area.rect.x + 14, area.rect.y + 12})
	lo, _ = ed_sel(&h, .Text_Area, "Area")
	testing.expectf(t, lo < 5, "after scrolling to the top a click should land on the first line, got %v", lo)
}
