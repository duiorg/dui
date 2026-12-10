package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Cur_App :: struct {
	pointer: bool,
}

cur_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cur_App)(data)
	ui.styles.pointer_on_buttons = state.pointer
	if dui.column(ui, {padding = dui.all(20), gap = 10}) {
		_ = dui.button(ui, "Save")
		actions := dui.menu_button(ui, "Actions")
		if dui.menu(ui, actions) {
			_ = dui.menu_item(ui, "Copy")
			_ = dui.menu_item(ui, "Delete", {disabled = true})
		}
	}
}

cur_over :: proc(harness: ^dt.Harness, role: dui.Role, label: string) -> dui.Cursor {
	dt.hover_on(harness, role, label)
	return harness.out.cursor
}

@(test)
cursor_buttons_arrow_on_mac :: proc(t: ^testing.T) {
	state: Cur_App
	harness: dt.Harness
	dt.start(&harness, cur_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, cur_over(&harness, .Button, "Save"), dui.Cursor.Default)
	dt.click_on(&harness, .Button, "Actions")
	testing.expect_value(t, cur_over(&harness, .Menu_Item, "Copy"), dui.Cursor.Default)
}

@(test)
cursor_buttons_hand_when_asked :: proc(t: ^testing.T) {
	state := Cur_App {
		pointer = true,
	}
	harness: dt.Harness
	dt.start(&harness, cur_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, cur_over(&harness, .Button, "Save"), dui.Cursor.Pointer)
	dt.click_on(&harness, .Button, "Actions")
	testing.expect_value(t, cur_over(&harness, .Menu_Item, "Copy"), dui.Cursor.Pointer)
	testing.expect_value(t, cur_over(&harness, .Menu_Item, "Delete"), dui.Cursor.Default)

	// The panel around the items too, so the hand doesn't blink on the way to one.
	copy := dt.find(&harness, dui.Role.Menu_Item, "Copy").rect
	dt.move(&harness, {copy.x + 8, copy.y - 2})
	testing.expect_value(t, harness.out.cursor, dui.Cursor.Pointer)
}

cur_drag_app :: proc(ui: ^dui.UI, _: rawptr) {
	if dui.column(ui, {padding = dui.all(20), clickable = true, label = "Row"}) {
		dui.drag_source(ui, Cur_Drag{})
		if dui.column(ui, {}) {
			actions := dui.menu_button(ui, "Actions")
			if dui.menu(ui, actions) {
				_ = dui.menu_item(ui, "Copy")
			}
		}
	}
}

Cur_Drag :: struct {}

@(test)
cursor_popup_ignores_what_it_opened_from :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, cur_drag_app)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	testing.expect_value(t, cur_over(&harness, .Menu_Item, "Copy"), dui.Cursor.Default)
}
