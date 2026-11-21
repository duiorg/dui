package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Pw_App :: struct {
	pass: strings.Builder,
}

pw_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Pw_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &s.pass, {label = "Password", placeholder = "Secret", password = true, width = doui.fixed(300)})
	}
}

@(private)
pw_setup :: proc(h: ^dt.Harness, s: ^Pw_App, platform: doui.Platform) {
	s.pass = strings.builder_make()
	dt.start(h, pw_app, s, platform = platform)
}

@(private)
pw_teardown :: proc(h: ^dt.Harness, s: ^Pw_App) {
	dt.stop(h)
	strings.builder_destroy(&s.pass)
}

@(private)
drawn :: proc(h: ^dt.Harness, text: string) -> bool {
	for c in h.out.commands do if c.kind == .Text && c.text == text do return true
	return false
}

@(test)
password_masks_text :: proc(t: ^testing.T) {
	s: Pw_App
	h: dt.Harness
	pw_setup(&h, &s, .Mac)
	defer pw_teardown(&h, &s)
	dt.click_on(&h, .Password_Field, "Password")
	dt.type(&h, "hunter2")
	testing.expect_value(t, strings.to_string(s.pass), "hunter2")
	testing.expect(t, drawn(&h, "•••••••"), "one bullet per character is drawn")
	testing.expect(t, !drawn(&h, "hunter2"), "clear text is not drawn")
	testing.expect_value(t, dt.find(&h, .Password_Field, "Password").value, "")
}

@(test)
password_bullet_per_grapheme :: proc(t: ^testing.T) {
	s: Pw_App
	h: dt.Harness
	pw_setup(&h, &s, .Mac)
	defer pw_teardown(&h, &s)
	dt.click_on(&h, .Password_Field, "Password")
	dt.paste_text(&h, "a👍🏽b")
	testing.expect(t, drawn(&h, "•••"), "a flag-like emoji is one bullet")
	dt.key(&h, .Left)
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.pass), "ab")
	testing.expect(t, drawn(&h, "••"), "backspace removes one grapheme")
}

@(test)
password_editing_and_click :: proc(t: ^testing.T) {
	s: Pw_App
	h: dt.Harness
	pw_setup(&h, &s, .Mac)
	defer pw_teardown(&h, &s)
	dt.click_on(&h, .Password_Field, "Password")
	dt.type(&h, "abcdef")
	dt.key(&h, .Left)
	dt.key(&h, .Left)
	dt.key(&h, .Backspace)
	testing.expect_value(t, strings.to_string(s.pass), "abcef")
	dt.key(&h, .Home)
	dt.key(&h, .Delete)
	testing.expect_value(t, strings.to_string(s.pass), "bcef")
	testing.expect(t, drawn(&h, "••••"), "caret and deletion work on masked text")
	n := dt.find(&h, .Password_Field, "Password")
	cw: f32 = 14 * 0.6
	dt.click(&h, {n.rect.x + 10 + cw * 2.2, n.rect.y + n.rect.h / 2})
	a, b := sel(&h, .Password_Field, "Password")
	testing.expect_value(t, a, 2)
	testing.expect_value(t, b, 2)
}

@(test)
password_ime_composition_masked :: proc(t: ^testing.T) {
	s: Pw_App
	h: dt.Harness
	pw_setup(&h, &s, .Mac)
	defer pw_teardown(&h, &s)
	dt.click_on(&h, .Password_Field, "Password")
	dt.type(&h, "ab")
	dt.compose(&h, "にほ", 6)
	testing.expect(t, drawn(&h, "••••"), "composition is masked too")
	testing.expect(t, !drawn(&h, "にほ"), "composition text is not drawn")
	testing.expect_value(t, strings.to_string(s.pass), "ab")
}

@(test)
password_a11y_secure_field :: proc(t: ^testing.T) {
	s: Pw_App
	h: dt.Harness
	pw_setup(&h, &s, .Mac)
	defer pw_teardown(&h, &s)
	dt.click_on(&h, .Password_Field, "Password")
	dt.type(&h, "hunter2")
	testing.expect(t, dt.has(&h, .Password_Field, "Password"), "reported as a password field")
	testing.expect(t, !dt.has(&h, .Text_Field, "Password"), "not reported as a plain text field")
	n := dt.find(&h, .Password_Field, "Password")
	testing.expect_value(t, n.value, "")
	testing.expect_value(t, dt.focused(&h).role, doui.Role.Password_Field)
}

@(test)
password_copy_and_cut_blocked :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Pw_App
		h: dt.Harness
		pw_setup(&h, &s, p)
		prim := prim_of(p)
		dt.click_on(&h, .Password_Field, "Password")
		dt.type(&h, "secret")
		dt.key(&h, .A, {prim})
		dt.set_clipboard(&h, "keep")
		dt.key(&h, .C, {prim})
		testing.expect_value(t, dt.clipboard(&h), "keep")
		dt.key(&h, .X, {prim})
		testing.expect_value(t, strings.to_string(s.pass), "secret")
		testing.expect_value(t, dt.clipboard(&h), "keep")
		dt.key(&h, .Menu)
		testing.expect(t, !enabled(&h, "Cut"), "menu cut disabled")
		testing.expect(t, !enabled(&h, "Copy"), "menu copy disabled")
		testing.expect(t, enabled(&h, "Paste"), "menu paste enabled")
		testing.expect(t, enabled(&h, "Select All"), "menu select all enabled")
		dt.key(&h, .Escape)
		dt.set_clipboard(&h, "pw1")
		dt.key(&h, .V, {prim})
		testing.expect_value(t, strings.to_string(s.pass), "pw1")
		pw_teardown(&h, &s)
	}
}
