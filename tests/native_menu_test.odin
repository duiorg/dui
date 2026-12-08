package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

@(private)
nm_labels :: proc(harness: ^dt.Harness) -> []string {
	labels := make([dynamic]string, context.temp_allocator)
	if harness.out.menu == nil do return labels[:]

	for menu_item in harness.out.menu.items {
		switch menu_item.kind {
		case .Item, .Label, .Submenu:
			append(&labels, menu_item.label)
		case .Separator:
			append(&labels, "-")
		case .Submenu_End:
			append(&labels, "<")
		}
	}
	return labels[:]
}

@(private)
nm_pick :: proc(harness: ^dt.Harness, label: string) {
	picked_id: dui.Id
	for menu_item in harness.out.menu.items {
		if menu_item.kind == .Item && menu_item.label == label {
			picked_id = menu_item.id
		}
	}

	dui.input_menu_result(&harness.ui, picked_id)
	dt.frame(harness)
}

@(private)
nm_item :: proc(harness: ^dt.Harness, label: string) -> dui.Native_Item {
	if harness.out.menu == nil do return {}

	for menu_item in harness.out.menu.items {
		if menu_item.kind == .Item && menu_item.label == label {
			return menu_item
		}
	}
	return {}
}

@(private)
nm_same :: proc(got: []string, want: []string) -> bool {
	if len(got) != len(want) do return false

	for label, label_idx in got {
		if label != want[label_idx] do return false
	}
	return true
}

@(test)
native_field_menu :: proc(t: ^testing.T) {
	state: Tm_App
	harness: dt.Harness
	tm_setup(&harness, &state, .Mac)
	defer tm_teardown(&harness, &state)

	harness.ui.host.native_menus = true
	dt.click_on(&harness, .Text_Field, "Name")
	dt.type(&harness, "hello")
	name_field := dt.find(&harness, .Text_Field, "Name")
	testing.expect(t, .Has_Menu in name_field.states, "field says it has a menu")

	dt.click(&harness, dt.center(name_field), .Right)
	testing.expect(t, harness.out.menu != nil, "right click asks the host for a menu")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "no drawn menu")
	testing.expect(
		t,
		nm_same(
			nm_labels(&harness)[:9],
			{"Undo", "Redo", "-", "Cut", "Copy", "Paste", "Delete", "-", "Select All"},
		),
		"text menu items",
	)
	testing.expect(t, nm_item(&harness, "Cut").disabled, "cut disabled without selection")
	testing.expect(t, nm_item(&harness, "Cut").shortcut == "⌘X", "shortcut passed on")

	nm_pick(&harness, "Select All")
	testing.expect(t, harness.out.menu == nil, "request consumed")

	name_field = dt.find(&harness, .Text_Field, "Name")
	testing.expect(t, name_field.sel_start == 0 && name_field.sel_end == 5, "select all picked")

	dt.click(&harness, dt.center(name_field), .Right)
	testing.expect(t, !nm_item(&harness, "Copy").disabled, "copy enabled with selection")

	nm_pick(&harness, "Copy")
	testing.expect_value(t, dt.clipboard(&harness), "hello")

	dt.frame(&harness)
	testing.expect(t, harness.out.menu == nil, "no menu again")
}

@(test)
native_menu_by_key_and_a11y :: proc(t: ^testing.T) {
	state: Tm_App
	harness: dt.Harness
	tm_setup(&harness, &state, .Mac)
	defer tm_teardown(&harness, &state)

	harness.ui.host.native_menus = true
	dt.click_on(&harness, .Text_Field, "Name")
	dt.key(&harness, .Menu)
	testing.expect(t, harness.out.menu != nil, "menu key asks for a menu")

	dui.input_menu_result(&harness.ui, 0)
	dt.frame(&harness)
	testing.expect(t, harness.out.menu == nil, "cancel clears it")

	locked_field := dt.find(&harness, .Text_Field, "Locked")
	dui.input_a11y(&harness.ui, locked_field.id, .Show_Menu)
	dt.frame(&harness)
	testing.expect(
		t,
		nm_same(
			nm_labels(&harness)[:9],
			{"Undo", "Redo", "-", "Cut", "Copy", "Paste", "Delete", "-", "Select All"},
		),
		"show menu action",
	)
	testing.expect(t, nm_item(&harness, "Paste").disabled, "paste disabled when read-only")

	dui.input_menu_result(&harness.ui, 0)
	dt.frame(&harness)

	scratch := dt.find(&harness, .Text_Field, "Scratch")
	testing.expect(t, .Has_Menu not_in scratch.states, "no_context_menu field has no menu")

	dt.click(&harness, dt.center(scratch), .Right)
	testing.expect(t, harness.out.menu == nil, "no request for no_context_menu")
}

Nm_App :: struct {
	last:  string,
	check: bool,
}

nm_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Nm_App)(data)
	dui.button(ui, "Target")
	if dui.context_menu(ui) {
		dui.menu_label(ui, "View")
		dui.menu_check(ui, "Wrap", &state.check)
		if dui.submenu(ui, "Share") {
			if dui.menu_item(ui, "Email") {
				state.last = "email"
			}
			if dui.menu_item(ui, "Off", {disabled = true}) {
				state.last = "off"
			}
		}
		if dui.menu_item(ui, "Reload", {shortcut = "⌘R"}) {
			state.last = "reload"
		}
	}
}

@(test)
native_menu_structure :: proc(t: ^testing.T) {
	state: Nm_App
	harness: dt.Harness
	dt.start(&harness, nm_app, &state)
	defer dt.stop(&harness)

	harness.ui.host.native_menus = true
	dt.click(&harness, dt.center(dt.find(&harness, .Button, "Target")), .Right)
	testing.expect(
		t,
		nm_same(nm_labels(&harness), {"View", "Wrap", "Share", "Email", "Off", "<", "Reload"}),
		"nested items in order",
	)

	nm_pick(&harness, "Email")
	testing.expect_value(t, state.last, "email")

	dt.click(&harness, dt.center(dt.find(&harness, .Button, "Target")), .Right)
	testing.expect(t, !harness.out.menu.items[1].checked, "check off")

	nm_pick(&harness, "Wrap")
	testing.expect(t, state.check, "check toggled")

	dt.click(&harness, dt.center(dt.find(&harness, .Button, "Target")), .Right)
	testing.expect(t, harness.out.menu.items[1].checked, "check on")

	nm_pick(&harness, "Off")
	testing.expect_value(t, state.last, "email")

	dt.click(&harness, dt.center(dt.find(&harness, .Button, "Target")), .Right)
	nm_pick(&harness, "Reload")
	testing.expect_value(t, state.last, "reload")
}

@(test)
native_menu_after_ctrl_click_leaves_left_clicks_alone :: proc(t: ^testing.T) {
	state: Tm_App
	harness: dt.Harness
	tm_setup(&harness, &state, .Mac)
	defer tm_teardown(&harness, &state)

	harness.ui.host.native_menus = true
	pos := dt.center(dt.find(&harness, .Text_Field, "Name"))

	harness.ui.mods = {.Ctrl}
	dt.press(&harness, pos)
	testing.expect(t, harness.out.menu != nil, "ctrl+click asks for a menu")

	// the menu loop eats the left release, so the window releases Right after it
	dui.input_menu_result(&harness.ui, 0)
	dui.input_pointer_button(&harness.ui, .Right, false, pos)
	harness.ui.mods = {}
	dt.frame(&harness)

	away := pos + {0, 200}
	dt.move(&harness, away)
	dt.press(&harness, away)
	testing.expect(t, harness.ui.pointer.down[.Left], "plain press is a left press")
	testing.expect(t, !harness.ui.pointer.down[.Right], "plain press is not a right press")
}
