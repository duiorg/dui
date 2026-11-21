package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:strings"
import "core:testing"

Tm_App :: struct {
	name:    strings.Builder,
	locked:  strings.Builder,
	scratch: strings.Builder,
	body:    string,
}

tm_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Tm_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10}) {
		doui.field(ui, &s.name, {label = "Name", width = doui.fixed(300)})
		doui.field(ui, &s.locked, {label = "Locked", read_only = true, width = doui.fixed(300)})
		doui.field(ui, &s.scratch, {label = "Scratch", no_context_menu = true, width = doui.fixed(300)})
		doui.text(ui, s.body, {selectable = true, width = doui.fixed(300)})
	}
}

@(private)
tm_setup :: proc(h: ^dt.Harness, s: ^Tm_App, platform: doui.Platform) {
	s.name = strings.builder_make()
	s.locked = strings.builder_make()
	strings.write_string(&s.locked, "locked")
	s.scratch = strings.builder_make()
	s.body = "alpha beta gamma delta"
	dt.start(h, tm_app, s, platform = platform)
}

@(private)
tm_teardown :: proc(h: ^dt.Harness, s: ^Tm_App) {
	dt.stop(h)
	strings.builder_destroy(&s.name)
	strings.builder_destroy(&s.locked)
	strings.builder_destroy(&s.scratch)
}

@(private)
enabled :: proc(h: ^dt.Harness, label: string) -> bool {
	return .Disabled not_in dt.find(h, .Menu_Item, label).states
}

@(test)
field_menu_actions :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Tm_App
		h: dt.Harness
		tm_setup(&h, &s, p)
		prim := prim_of(p)
		dt.click_on(&h, .Text_Field, "Name")
		dt.type(&h, "hello")
		dt.key(&h, .Menu)
		testing.expect(t, dt.has(&h, .Menu_Item, "Cut"), "menu opens with the Menu key")
		testing.expect(t, dt.has(&h, .Menu_Item, "Select All"), "select all item")
		testing.expect(t, !enabled(&h, "Cut"), "cut disabled without selection")
		testing.expect(t, !enabled(&h, "Copy"), "copy disabled without selection")
		testing.expect(t, !enabled(&h, "Paste"), "paste disabled with an empty clipboard")
		dt.key(&h, .Escape)
		dt.set_clipboard(&h, "x")
		dt.key(&h, .Menu)
		testing.expect(t, enabled(&h, "Paste"), "paste enabled")
		hint := p == .Mac ? "⌘C" : "Ctrl+C"
		testing.expect_value(t, dt.find(&h, .Menu_Item, "Copy").shortcut, hint)
		dt.key(&h, .Escape)
		testing.expect(t, !dt.has(&h, .Menu, ""), "escape closes the menu")
		testing.expect_value(t, dt.focused(&h).label, "Name")
		dt.key(&h, .A, {prim})
		dt.key(&h, .Menu)
		testing.expect(t, enabled(&h, "Copy"), "copy enabled with selection")
		dt.click_on(&h, .Menu_Item, "Copy")
		testing.expect_value(t, dt.clipboard(&h), "hello")
		testing.expect(t, !dt.has(&h, .Menu, ""), "menu closed after pick")
		testing.expect_value(t, dt.focused(&h).label, "Name")
		dt.set_clipboard(&h, "x")
		dt.key(&h, .Menu)
		dt.click_on(&h, .Menu_Item, "Paste")
		testing.expect_value(t, strings.to_string(s.name), "x")
		dt.key(&h, .A, {prim})
		dt.key(&h, .Menu)
		dt.click_on(&h, .Menu_Item, "Cut")
		testing.expect_value(t, strings.to_string(s.name), "")
		testing.expect_value(t, dt.clipboard(&h), "x")
		tm_teardown(&h, &s)
	}
}

@(test)
field_menu_right_click_selection :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Tm_App
		h: dt.Harness
		tm_setup(&h, &s, p)
		dt.click_on(&h, .Text_Field, "Name")
		dt.type(&h, "hello world")
		n := dt.find(&h, .Text_Field, "Name")
		cw: f32 = 14 * 0.6
		x0 := n.rect.x + 10
		y := n.rect.y + n.rect.h / 2
		dt.drag(&h, {x0 + cw * 1.2, y}, {x0 + cw * 4.2, y})
		a, b := sel(&h, .Text_Field, "Name")
		testing.expect_value(t, a, 1)
		testing.expect_value(t, b, 4)
		dt.click(&h, {x0 + cw * 2.2, y}, .Right)
		testing.expect(t, dt.has(&h, .Menu_Item, "Copy"), "right click opens the menu")
		a, b = sel(&h, .Text_Field, "Name")
		testing.expect_value(t, a, 1)
		testing.expect_value(t, b, 4)
		testing.expect(t, enabled(&h, "Copy"), "selection kept by right click inside it")
		dt.key(&h, .Escape)
		dt.click(&h, {x0 + cw * 8.2, y}, .Right)
		a, b = sel(&h, .Text_Field, "Name")
		testing.expect_value(t, a, 8)
		testing.expect_value(t, b, 8)
		testing.expect(t, !enabled(&h, "Copy"), "right click outside moves the caret")
		tm_teardown(&h, &s)
	}
}

@(test)
field_menu_read_only_and_off :: proc(t: ^testing.T) {
	s: Tm_App
	h: dt.Harness
	tm_setup(&h, &s, .Mac)
	defer tm_teardown(&h, &s)
	dt.click_on(&h, .Text_Field, "Locked")
	dt.key(&h, .A, {.Cmd})
	dt.key(&h, .Menu)
	testing.expect(t, !enabled(&h, "Cut"), "cut disabled when read only")
	testing.expect(t, !enabled(&h, "Paste"), "paste disabled when read only")
	testing.expect(t, enabled(&h, "Copy"), "copy allowed when read only")
	dt.key(&h, .Escape)
	dt.click_on(&h, .Text_Field, "Scratch")
	dt.key(&h, .Menu)
	testing.expect(t, !dt.has(&h, .Menu, ""), "no_context_menu turns the menu off")
	dt.click(&h, {dt.find(&h, .Text_Field, "Scratch").rect.x + 20, dt.find(&h, .Text_Field, "Scratch").rect.y + 10}, .Right)
	testing.expect(t, !dt.has(&h, .Menu_Item, "Copy"), "no right click menu either")
}

@(test)
selectable_menu_items :: proc(t: ^testing.T) {
	for p in ([?]doui.Platform{.Mac, .Windows}) {
		s: Tm_App
		h: dt.Harness
		tm_setup(&h, &s, p)
		n := dt.find(&h, .Static_Text, s.body)
		dt.click(&h, {n.rect.x + 4, n.rect.y + n.rect.h / 2}, .Right)
		testing.expect(t, dt.has(&h, .Menu_Item, "Copy"), "copy item")
		testing.expect(t, !dt.has(&h, .Menu_Item, "Cut"), "no cut on selectable text")
		testing.expect(t, !dt.has(&h, .Menu_Item, "Paste"), "no paste on selectable text")
		testing.expect(t, !enabled(&h, "Copy"), "copy disabled without selection")
		testing.expect(t, enabled(&h, "Select All"), "select all enabled")
		dt.click_on(&h, .Menu_Item, "Select All")
		a, b := sel(&h, .Static_Text, s.body)
		testing.expect_value(t, a, 0)
		testing.expect_value(t, b, len(s.body))
		dt.click(&h, {n.rect.x + 4, n.rect.y + n.rect.h / 2}, .Right)
		testing.expect(t, enabled(&h, "Copy"), "copy enabled after select all")
		dt.click_on(&h, .Menu_Item, "Copy")
		testing.expect_value(t, dt.clipboard(&h), s.body)
		tm_teardown(&h, &s)
	}
}

@(test)
selectable_right_click_keeps_word_selection :: proc(t: ^testing.T) {
	s: Tm_App
	h: dt.Harness
	tm_setup(&h, &s, .Mac)
	defer tm_teardown(&h, &s)
	n := dt.find(&h, .Static_Text, s.body)
	cw: f32 = 14 * 0.6
	p := doui.Vec2{n.rect.x + cw * 7.2, n.rect.y + n.rect.h / 2}
	dt.double_click(&h, p)
	a, b := sel(&h, .Static_Text, s.body)
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 10)
	dt.click(&h, p, .Right)
	a, b = sel(&h, .Static_Text, s.body)
	testing.expect_value(t, a, 6)
	testing.expect_value(t, b, 10)
	testing.expect(t, enabled(&h, "Copy"), "copy enabled")
	dt.key(&h, .Escape)
	dt.key(&h, .Menu)
	testing.expect(t, dt.has(&h, .Menu_Item, "Select All"), "menu key opens the selectable text menu")
}
