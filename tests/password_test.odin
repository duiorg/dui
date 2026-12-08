package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:strings"
import "core:testing"

Pw_App :: struct {
	pass: strings.Builder,
}

pw_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Pw_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		dui.field(
			ui,
			&state.pass,
			{label = "Password", placeholder = "Secret", password = true, width = dui.fixed(300)},
		)
	}
}

@(private)
pw_setup :: proc(harness: ^dt.Harness, state: ^Pw_App, platform: dui.Platform) {
	state.pass = strings.builder_make()
	dt.start(harness, pw_app, state, platform = platform)
}

@(private)
pw_teardown :: proc(harness: ^dt.Harness, state: ^Pw_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.pass)
}

@(private)
drawn :: proc(harness: ^dt.Harness, text: string) -> bool {
	for command in harness.out.commands {
		if command.kind == .Text && command.text == text {
			return true
		}
	}
	return false
}

@(test)
password_masks_text :: proc(t: ^testing.T) {
	state: Pw_App
	harness: dt.Harness
	pw_setup(&harness, &state, .Mac)
	defer pw_teardown(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Password")
	dt.type(&harness, "hunter2")
	testing.expect_value(t, strings.to_string(state.pass), "hunter2")
	testing.expect(
		t,
		drawn(&harness, "•••••••"),
		"one bullet per character is drawn",
	)
	testing.expect(t, !drawn(&harness, "hunter2"), "clear text is not drawn")
	testing.expect_value(t, dt.find(&harness, .Password_Field, "Password").value, "")
}

@(test)
password_bullet_per_grapheme :: proc(t: ^testing.T) {
	state: Pw_App
	harness: dt.Harness
	pw_setup(&harness, &state, .Mac)
	defer pw_teardown(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Password")
	dt.paste_text(&harness, "a👍🏽b")
	testing.expect(t, drawn(&harness, "•••"), "a flag-like emoji is one bullet")

	dt.key(&harness, .Left)
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.pass), "ab")
	testing.expect(t, drawn(&harness, "••"), "backspace removes one grapheme")
}

@(test)
password_editing_and_click :: proc(t: ^testing.T) {
	state: Pw_App
	harness: dt.Harness
	pw_setup(&harness, &state, .Mac)
	defer pw_teardown(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Password")
	dt.type(&harness, "abcdef")
	dt.key(&harness, .Left)
	dt.key(&harness, .Left)
	dt.key(&harness, .Backspace)
	testing.expect_value(t, strings.to_string(state.pass), "abcef")

	dt.key(&harness, .Home)
	dt.key(&harness, .Delete)
	testing.expect_value(t, strings.to_string(state.pass), "bcef")
	testing.expect(t, drawn(&harness, "••••"), "caret and deletion work on masked text")

	password_node := dt.find(&harness, .Password_Field, "Password")
	text_x := password_node.rect.x + 10
	dt.click(
		&harness,
		{text_x + FAKE_CHAR_WIDTH * 2.2, password_node.rect.y + password_node.rect.h / 2},
	)
	sel_start, sel_end := sel(&harness, .Password_Field, "Password")
	testing.expect_value(t, sel_start, 2)
	testing.expect_value(t, sel_end, 2)
}

@(test)
password_ime_composition_ignored :: proc(t: ^testing.T) {
	state: Pw_App
	harness: dt.Harness
	pw_setup(&harness, &state, .Mac)
	defer pw_teardown(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Password")
	dt.type(&harness, "ab")
	dt.compose(&harness, "にほ", 6)
	testing.expect(t, !drawn(&harness, "••••"), "password fields take no composition")
	testing.expect(t, !drawn(&harness, "にほ"), "composition text is not drawn")
	testing.expect_value(t, strings.to_string(state.pass), "ab")
}

@(test)
password_a11y_secure_field :: proc(t: ^testing.T) {
	state: Pw_App
	harness: dt.Harness
	pw_setup(&harness, &state, .Mac)
	defer pw_teardown(&harness, &state)

	dt.click_on(&harness, .Password_Field, "Password")
	dt.type(&harness, "hunter2")
	testing.expect(
		t,
		dt.has(&harness, .Password_Field, "Password"),
		"reported as a password field",
	)
	testing.expect(
		t,
		!dt.has(&harness, .Text_Field, "Password"),
		"not reported as a plain text field",
	)

	password_node := dt.find(&harness, .Password_Field, "Password")
	testing.expect_value(t, password_node.value, "")
	testing.expect_value(t, dt.focused(&harness).role, dui.Role.Password_Field)
}

@(test)
password_copy_and_cut_blocked :: proc(t: ^testing.T) {
	for platform in ([?]dui.Platform{.Mac, .Windows}) {
		state: Pw_App
		harness: dt.Harness
		pw_setup(&harness, &state, platform)
		primary := prim_of(platform)

		dt.click_on(&harness, .Password_Field, "Password")
		dt.type(&harness, "secret")
		dt.key(&harness, .A, {primary})
		dt.set_clipboard(&harness, "keep")
		dt.key(&harness, .C, {primary})
		testing.expect_value(t, dt.clipboard(&harness), "keep")

		dt.key(&harness, .X, {primary})
		testing.expect_value(t, strings.to_string(state.pass), "secret")
		testing.expect_value(t, dt.clipboard(&harness), "keep")

		dt.key(&harness, .Menu)
		testing.expect(t, !enabled(&harness, "Cut"), "menu cut disabled")
		testing.expect(t, !enabled(&harness, "Copy"), "menu copy disabled")
		testing.expect(t, enabled(&harness, "Paste"), "menu paste enabled")
		testing.expect(
			t,
			!enabled(&harness, "Select All"),
			"menu select all disabled with all selected",
		)

		dt.key(&harness, .Escape)
		dt.set_clipboard(&harness, "pw1")
		dt.key(&harness, .V, {primary})
		testing.expect_value(t, strings.to_string(state.pass), "pw1")

		pw_teardown(&harness, &state)
	}
}
