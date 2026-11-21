package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

@(private)
nm_labels :: proc(h: ^dt.Harness) -> []string {
	out := make([dynamic]string, context.temp_allocator)
	if h.out.menu == nil do return out[:]
	for it in h.out.menu.items {
		switch it.kind {
		case .Item, .Label, .Submenu:
			append(&out, it.label)
		case .Separator:
			append(&out, "-")
		case .Submenu_End:
			append(&out, "<")
		}
	}
	return out[:]
}

@(private)
nm_pick :: proc(h: ^dt.Harness, label: string) {
	id: doui.Id
	for it in h.out.menu.items do if it.kind == .Item && it.label == label do id = it.id
	doui.input_menu_result(&h.ui, id)
	dt.frame(h)
}

@(private)
nm_same :: proc(a: []string, b: []string) -> bool {
	if len(a) != len(b) do return false
	for x, i in a do if x != b[i] do return false
	return true
}

@(test)
native_field_menu :: proc(t: ^testing.T) {
	s: Tm_App
	h: dt.Harness
	tm_setup(&h, &s, .Mac)
	defer tm_teardown(&h, &s)
	h.ui.host.native_menus = true
	dt.click_on(&h, .Text_Field, "Name")
	dt.type(&h, "hello")
	f := dt.find(&h, .Text_Field, "Name")
	testing.expect(t, .Has_Menu in f.states, "field says it has a menu")
	dt.click(&h, dt.center(f), .Right)
	testing.expect(t, h.out.menu != nil, "right click asks the host for a menu")
	testing.expect(t, !dt.has(&h, .Menu, ""), "no drawn menu")
	testing.expect(t, nm_same(nm_labels(&h), {"Cut", "Copy", "Paste", "-", "Select All"}), "text menu items")
	testing.expect(t, h.out.menu.items[0].disabled, "cut disabled without selection")
	testing.expect(t, h.out.menu.items[0].shortcut == "⌘X", "shortcut passed on")
	nm_pick(&h, "Select All")
	testing.expect(t, h.out.menu == nil, "request consumed")
	f = dt.find(&h, .Text_Field, "Name")
	testing.expect(t, f.sel_start == 0 && f.sel_end == 5, "select all picked")
	dt.click(&h, dt.center(f), .Right)
	testing.expect(t, !h.out.menu.items[1].disabled, "copy enabled with selection")
	nm_pick(&h, "Copy")
	testing.expect_value(t, dt.clipboard(&h), "hello")
	dt.frame(&h)
	testing.expect(t, h.out.menu == nil, "no menu again")
}

@(test)
native_menu_by_key_and_a11y :: proc(t: ^testing.T) {
	s: Tm_App
	h: dt.Harness
	tm_setup(&h, &s, .Mac)
	defer tm_teardown(&h, &s)
	h.ui.host.native_menus = true
	dt.click_on(&h, .Text_Field, "Name")
	dt.key(&h, .Menu)
	testing.expect(t, h.out.menu != nil, "menu key asks for a menu")
	doui.input_menu_result(&h.ui, 0)
	dt.frame(&h)
	testing.expect(t, h.out.menu == nil, "cancel clears it")
	f := dt.find(&h, .Text_Field, "Locked")
	doui.input_a11y(&h.ui, f.id, .Show_Menu)
	dt.frame(&h)
	testing.expect(t, nm_same(nm_labels(&h), {"Cut", "Copy", "Paste", "-", "Select All"}), "show menu action")
	testing.expect(t, h.out.menu.items[2].disabled, "paste disabled when read-only")
	doui.input_menu_result(&h.ui, 0)
	dt.frame(&h)
	sc := dt.find(&h, .Text_Field, "Scratch")
	testing.expect(t, .Has_Menu not_in sc.states, "no_context_menu field has no menu")
	dt.click(&h, dt.center(sc), .Right)
	testing.expect(t, h.out.menu == nil, "no request for no_context_menu")
}

Nm_App :: struct {
	last:  string,
	check: bool,
}

nm_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Nm_App)(data)
	doui.button(ui, "Target")
	if doui.context_menu(ui) {
		doui.menu_label(ui, "View")
		doui.menu_check(ui, "Wrap", &s.check)
		if doui.submenu(ui, "Share") {
			if doui.menu_item(ui, "Email") do s.last = "email"
			if doui.menu_item(ui, "Off", {disabled = true}) do s.last = "off"
		}
		if doui.menu_item(ui, "Reload", {shortcut = "⌘R"}) do s.last = "reload"
	}
}

@(test)
native_menu_structure :: proc(t: ^testing.T) {
	s: Nm_App
	h: dt.Harness
	dt.start(&h, nm_app, &s)
	defer dt.stop(&h)
	h.ui.host.native_menus = true
	dt.click(&h, dt.center(dt.find(&h, .Button, "Target")), .Right)
	testing.expect(t, nm_same(nm_labels(&h), {"View", "Wrap", "Share", "Email", "Off", "<", "Reload"}), "nested items in order")
	nm_pick(&h, "Email")
	testing.expect_value(t, s.last, "email")
	dt.click(&h, dt.center(dt.find(&h, .Button, "Target")), .Right)
	testing.expect(t, !h.out.menu.items[1].checked, "check off")
	nm_pick(&h, "Wrap")
	testing.expect(t, s.check, "check toggled")
	dt.click(&h, dt.center(dt.find(&h, .Button, "Target")), .Right)
	testing.expect(t, h.out.menu.items[1].checked, "check on")
	nm_pick(&h, "Off")
	testing.expect_value(t, s.last, "email")
	dt.click(&h, dt.center(dt.find(&h, .Button, "Target")), .Right)
	nm_pick(&h, "Reload")
	testing.expect_value(t, s.last, "reload")
}
