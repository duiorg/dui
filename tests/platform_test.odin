package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Pl_App :: struct {
	name:          strings.Builder,
	body:          string,
	shortcut_hits: int,
}

pl_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Pl_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &state.name, {label = "Name", width = doui.fixed(300)})
		doui.text(ui, state.body, {selectable = true, width = doui.fixed(300)})
		if doui.shortcut(ui, {doui.primary_mod(ui)}, .K) {
			state.shortcut_hits += 1
		}
	}
}

pl_setup :: proc(harness: ^dt.Harness, state: ^Pl_App, platform: doui.Platform) {
	state.name = strings.builder_make()
	state.body = "alpha beta gamma delta"
	dt.start(harness, pl_app, state, platform = platform)
}

pl_teardown :: proc(harness: ^dt.Harness, state: ^Pl_App) {
	dt.stop(harness)
	strings.builder_destroy(&state.name)
}

prim_of :: proc(platform: doui.Platform) -> doui.Mod {
	if platform == .Mac {
		return .Cmd
	}
	return .Ctrl
}

@(test)
windows_ctrl_edit_shortcuts :: proc(t: ^testing.T) {
	state: Pl_App
	harness: dt.Harness
	pl_setup(&harness, &state, .Windows)
	defer pl_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "alpha beta")
	dt.key(&harness, .Left, {.Ctrl})
	sel_start, sel_end := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 6)

	dt.key(&harness, .Right, {.Ctrl})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 10)
	testing.expect_value(t, sel_end, 10)

	dt.key(&harness, .Left, {.Ctrl, .Shift})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 6)
	testing.expect_value(t, sel_end, 10)

	dt.key(&harness, .A, {.Ctrl})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 10)

	dt.key(&harness, .C, {.Ctrl})
	testing.expect_value(t, dt.clipboard(&harness), "alpha beta")

	dt.key(&harness, .X, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.name), "")
	testing.expect_value(t, dt.clipboard(&harness), "alpha beta")

	dt.key(&harness, .V, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.name), "alpha beta")

	dt.key(&harness, .Z, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.name), "")

	dt.key(&harness, .Z, {.Ctrl, .Shift})
	testing.expect_value(t, strings.to_string(state.name), "alpha beta")

	dt.key(&harness, .Z, {.Ctrl})
	dt.key(&harness, .Y, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.name), "alpha beta")

	dt.key(&harness, .Home, {.Ctrl})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)

	dt.key(&harness, .End, {.Ctrl})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 10)

	dt.key(&harness, .Backspace, {.Ctrl})
	testing.expect_value(t, strings.to_string(state.name), "alpha ")

	dt.key(&harness, .A, {.Cmd})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, sel_end)
	testing.expect_value(t, strings.to_string(state.name), "alpha ")
}

@(test)
mac_edit_shortcuts_unchanged :: proc(t: ^testing.T) {
	state: Pl_App
	harness: dt.Harness
	pl_setup(&harness, &state, .Mac)
	defer pl_teardown(&harness, &state)

	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "alpha beta")
	dt.key(&harness, .Left, {.Alt})
	sel_start, sel_end := sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 6)

	dt.key(&harness, .Right, {.Alt})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 10)

	dt.key(&harness, .Left, {.Cmd})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)

	dt.key(&harness, .Right, {.Ctrl})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)

	dt.key(&harness, .Right, {.Cmd})
	dt.key(&harness, .A, {.Ctrl})
	sel_start, _ = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)

	dt.key(&harness, .End)
	dt.key(&harness, .A, {.Cmd})
	sel_start, sel_end = sel(&harness, .Text_Field, "Name")
	testing.expect_value(t, sel_start, 0)
	testing.expect_value(t, sel_end, 10)
}

@(test)
emacs_keys_only_on_mac :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Pl_App
		harness: dt.Harness
		pl_setup(&harness, &state, platform)

		dt.click_on(&harness, .Text_Field, "Name")
		dt.type(&harness, "hello")
		dt.key(&harness, .Home)
		dt.key(&harness, .E, {.Ctrl})
		expected_caret := 0
		if platform == .Mac {
			expected_caret = 5
		}
		sel_start, _ := sel(&harness, .Text_Field, "Name")
		testing.expect_value(t, sel_start, expected_caret)

		pl_teardown(&harness, &state)
	}
}

@(test)
windows_ctrl_k_reaches_app_shortcut :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Pl_App
		harness: dt.Harness
		pl_setup(&harness, &state, platform)

		dt.click_on(&harness, .Text_Field, "Name")
		dt.type(&harness, "x")
		dt.key(&harness, .K, {prim_of(platform)})
		testing.expect_value(t, state.shortcut_hits, 1)

		pl_teardown(&harness, &state)
	}
}

@(test)
selectable_copy_follows_platform :: proc(t: ^testing.T) {
	for platform in ([?]doui.Platform{.Mac, .Windows}) {
		state: Pl_App
		harness: dt.Harness
		pl_setup(&harness, &state, platform)

		dt.click_on(&harness, .Static_Text, state.body)
		primary := prim_of(platform)

		dt.key(&harness, .A, {primary})
		sel_start, sel_end := sel(&harness, .Static_Text, state.body)
		testing.expect_value(t, sel_start, 0)
		testing.expect_value(t, sel_end, len(state.body))

		dt.set_clipboard(&harness, "keep")
		other_mod := doui.Mod.Cmd
		if primary == .Cmd {
			other_mod = .Ctrl
		}
		dt.key(&harness, .C, {other_mod})
		testing.expect_value(t, dt.clipboard(&harness), "keep")

		dt.key(&harness, .C, {primary})
		testing.expect_value(t, dt.clipboard(&harness), state.body)

		pl_teardown(&harness, &state)
	}
}
