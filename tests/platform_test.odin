package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Pl_App :: struct {
	name: strings.Builder,
	body: string,
	k:    int,
}

pl_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Pl_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &s.name, {label = "Name", width = doui.fixed(300)})
		doui.text(ui, s.body, {selectable = true, width = doui.fixed(300)})
		if doui.shortcut(ui, {doui.primary_mod(ui)}, .K) do s.k += 1
	}
}

pl_setup :: proc(h: ^dt.Harness, s: ^Pl_App, platform: doui.Platform) {
	s.name = strings.builder_make()
	s.body = "alpha beta gamma delta"
	dt.start(h, pl_app, s, platform = platform)
}

pl_teardown :: proc(h: ^dt.Harness, s: ^Pl_App) {
	dt.stop(h)
	strings.builder_destroy(&s.name)
}

prim_of :: proc(p: doui.Platform) -> doui.Mod {
	return p == .Mac ? .Cmd : .Ctrl
}

@(test)
windows_ctrl_edit_shortcuts :: proc(t: ^testing.T) {
	s: Pl_App
	h: dt.Harness
	pl_setup(&h, &s, .Windows)
	defer pl_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "alpha beta")
	dt.key(&h, .Left, {.Ctrl})
	a, b := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 6)
	dt.key(&h, .Right, {.Ctrl})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 10)
	testing.expect_value(t, b, 10)
	dt.key(&h, .Left, {.Ctrl, .Shift})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 10)
	dt.key(&h, .A, {.Ctrl})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	testing.expect_value(t, b, 10)
	dt.key(&h, .C, {.Ctrl})
	testing.expect_value(t, dt.clipboard(&h), "alpha beta")
	dt.key(&h, .X, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.name), "")
	testing.expect_value(t, dt.clipboard(&h), "alpha beta")
	dt.key(&h, .V, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.name), "alpha beta")
	dt.key(&h, .Z, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.name), "")
	dt.key(&h, .Z, {.Ctrl, .Shift})
	testing.expect_value(t, strings.to_string(s.name), "alpha beta")
	dt.key(&h, .Z, {.Ctrl})
	dt.key(&h, .Y, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.name), "alpha beta")
	dt.key(&h, .Home, {.Ctrl})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	dt.key(&h, .End, {.Ctrl})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 10)
	dt.key(&h, .Backspace, {.Ctrl})
	testing.expect_value(t, strings.to_string(s.name), "alpha ")
	dt.key(&h, .A, {.Cmd})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, b)
	testing.expect_value(t, strings.to_string(s.name), "alpha ")
}

@(test)
mac_edit_shortcuts_unchanged :: proc(t: ^testing.T) {
	s: Pl_App
	h: dt.Harness
	pl_setup(&h, &s, .Mac)
	defer pl_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "alpha beta")
	dt.key(&h, .Left, {.Alt})
	a, b := sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 6)
	dt.key(&h, .Right, {.Alt})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 10)
	dt.key(&h, .Left, {.Cmd})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	dt.key(&h, .Right, {.Ctrl})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	dt.key(&h, .Right, {.Cmd})
	dt.key(&h, .A, {.Ctrl})
	a, _ = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	dt.key(&h, .End)
	dt.key(&h, .A, {.Cmd})
	a, b = sel(&h, .Text_Field, "Name")
	testing.expect_value(t, a, 0)
	testing.expect_value(t, b, 10)
}

@(test)
emacs_keys_only_on_mac :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Pl_App
		h: dt.Harness
		pl_setup(&h, &s, p)
		dt.click_on(&h, .Text_Field, "Name")
		dt.type(&h, "hello")
		dt.key(&h, .Home)
		dt.key(&h, .E, {.Ctrl})
		a, _ := sel(&h, .Text_Field, "Name")
		testing.expect_value(t, a, p == .Mac ? 5 : 0)
		pl_teardown(&h, &s)
	}
}

@(test)
windows_ctrl_k_reaches_app_shortcut :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Pl_App
		h: dt.Harness
		pl_setup(&h, &s, p)
		dt.click_on(&h, .Text_Field, "Name")
		dt.type(&h, "x")
		dt.key(&h, .K, {prim_of(p)})
		testing.expect_value(t, s.k, 1)
		pl_teardown(&h, &s)
	}
}

@(test)
selectable_copy_follows_platform :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Pl_App
		h: dt.Harness
		pl_setup(&h, &s, p)
		dt.click_on(&h, .Static_Text, s.body)
		prim := prim_of(p)
		dt.key(&h, .A, {prim})
		a, b := sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, len(s.body))
		dt.set_clipboard(&h, "keep")
		other := prim == .Cmd ? doui.Mod.Ctrl : doui.Mod.Cmd
		dt.key(&h, .C, {other})
		testing.expect_value(t, dt.clipboard(&h), "keep")
		dt.key(&h, .C, {prim})
		testing.expect_value(t, dt.clipboard(&h), s.body)
		pl_teardown(&h, &s)
	}
}
