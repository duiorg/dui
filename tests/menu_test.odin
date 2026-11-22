package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

M_App :: struct {
	last:    string,
	grid:    bool,
	outside: int,
}

m_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^M_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, width = doui.grow()}) {
		if doui.menubar(ui) {
			if doui.menubar_menu(ui, "File") {
				if doui.menu_item(ui, "New", {shortcut = "⌘N"}) {
					state.last = "file.new"
				}
				if doui.menu_item(ui, "Open") {
					state.last = "file.open"
				}
			}
			if doui.menubar_menu(ui, "Edit") {
				if doui.menu_item(ui, "Undo") {
					state.last = "edit.undo"
				}
				if doui.menu_item(ui, "Redo") {
					state.last = "edit.redo"
				}
			}
			if doui.menubar_menu(ui, "View") {
				if doui.menu_check(ui, "Grid", &state.grid) {
					state.last = "view.grid"
				}
			}
		}
		actions := doui.menu_button(ui, "Actions")
		if doui.menu(ui, actions) {
			if doui.menu_item(ui, "Copy") {
				state.last = "copy"
			}
			if doui.menu_item(ui, "Cut") {
				state.last = "cut"
			}
			if doui.menu_item(ui, "Delete", {disabled = true}) {
				state.last = "delete"
			}
			doui.menu_separator(ui)
			if doui.submenu(ui, "Share") {
				if doui.menu_item(ui, "Email") {
					state.last = "email"
				}
				if doui.menu_item(ui, "Messages") {
					state.last = "messages"
				}
			}
			if doui.menu_item(ui, "Paste") {
				state.last = "paste"
			}
		}
		if doui.box(
			ui,
			{
				width = doui.fixed(300),
				height = doui.fixed(300),
				fill = ui.theme.muted,
				role = .Group,
				label = "Canvas",
			},
		) {
		}
		if doui.context_menu(ui) {
			if doui.menu_item(ui, "Inspect") {
				state.last = "inspect"
			}
			if doui.menu_item(ui, "Reload") {
				state.last = "reload"
			}
		}
		if doui.button(ui, "Outside").clicked {
			state.outside += 1
		}
	}
}

@(test)
dropdown_menu_keyboard :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	testing.expect(t, dt.has(&harness, .Menu, ""), "menu open")
	testing.expect(t, .Expanded in dt.find(&harness, .Button, "Actions").states, "expanded")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Copy")

	dt.key(&harness, .Down)
	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Share")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Paste")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Copy")

	dt.paste_text(&harness, "p")
	testing.expect_value(t, dt.focused(&harness).label, "Paste")

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.last, "paste")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "closed")
	testing.expect_value(t, dt.focused(&harness).label, "Actions")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Copy")

	dt.key(&harness, .Escape)
	testing.expect(t, !dt.has(&harness, .Menu, ""), "escape closes")
	testing.expect_value(t, dt.focused(&harness).label, "Actions")
}

@(test)
submenu_keyboard_and_hover :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	dt.key(&harness, .Down)
	dt.key(&harness, .Down)
	dt.key(&harness, .Down)
	dt.key(&harness, .Right)
	testing.expect_value(t, dt.focused(&harness).label, "Email")
	testing.expect(t, .Expanded in dt.find(&harness, .Menu_Item, "Share").states, "share expanded")

	dt.key(&harness, .Left)
	testing.expect_value(t, dt.focused(&harness).label, "Share")
	testing.expect(t, !dt.has(&harness, .Menu_Item, "Email"), "submenu closed")

	dt.hover_on(&harness, .Menu_Item, "Share")
	testing.expect(t, dt.has(&harness, .Menu_Item, "Email"), "hover opens submenu")

	email := dt.find(&harness, .Menu_Item, "Email")
	share := dt.find(&harness, .Menu_Item, "Share")
	testing.expect(t, email.rect.x >= share.rect.x + share.rect.w - 8, "submenu to the right")

	dt.click_on(&harness, .Menu_Item, "Messages")
	testing.expect_value(t, state.last, "messages")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "all menus closed")
}

@(test)
submenu_safe_triangle :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	dt.hover_on(&harness, .Menu_Item, "Share")
	share := dt.find(&harness, .Menu_Item, "Share")
	paste := dt.find(&harness, .Menu_Item, "Paste")
	start := doui.Vec2{share.rect.x + share.rect.w - 30, share.rect.y + share.rect.h / 2}
	dt.move(&harness, start)
	dt.move(&harness, {share.rect.x + share.rect.w - 6, paste.rect.y + 4})
	testing.expect(t, dt.has(&harness, .Menu_Item, "Email"), "submenu stays open inside triangle")

	dt.advance(&harness, 0.5)
	testing.expect(t, !dt.has(&harness, .Menu_Item, "Email"), "closes after grace period")
	testing.expect_value(t, dt.focused(&harness).label, "Paste")
}

@(test)
menu_click_outside_is_consumed :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	dt.click_on(&harness, .Button, "Outside")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "closed")
	testing.expect_value(t, state.outside, 0)

	dt.click_on(&harness, .Button, "Outside")
	testing.expect_value(t, state.outside, 1)

	dt.click_on(&harness, .Button, "Actions")
	dt.click_on(&harness, .Menu_Item, "Delete")
	testing.expect_value(t, state.last, "")
}

@(test)
context_menu_right_click :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	canvas := dt.find(&harness, .Group, "Canvas")
	click_pos := doui.Vec2{canvas.rect.x + 40, canvas.rect.y + 30}
	dt.click(&harness, click_pos, .Right)
	testing.expect(t, dt.has(&harness, .Menu_Item, "Inspect"), "context menu open")

	menu_node := dt.find(&harness, .Menu, "")
	opens_at_pointer := abs(menu_node.rect.x - click_pos.x) < 1 && menu_node.rect.y >= click_pos.y
	testing.expect(t, opens_at_pointer, "opens at pointer")

	dt.key(&harness, .Down)
	dt.key(&harness, .Down)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.last, "reload")
}

@(test)
menubar_navigation :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Menu_Item, "File")
	testing.expect(t, dt.has(&harness, .Menu_Item, "New"), "file open")

	dt.hover_on(&harness, .Menu_Item, "Edit")
	testing.expect(t, dt.has(&harness, .Menu_Item, "Undo"), "hover switches")
	testing.expect(t, !dt.has(&harness, .Menu_Item, "New"), "file closed")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Undo")

	dt.key(&harness, .Right)
	testing.expect(t, dt.has(&harness, .Menu_Item, "Grid"), "right moves to View")
	testing.expect_value(t, dt.focused(&harness).label, "Grid")

	dt.key(&harness, .Enter)
	testing.expect(t, state.grid, "grid toggled")
	testing.expect_value(t, state.last, "view.grid")
	testing.expect_value(t, dt.focused(&harness).label, "View")

	dt.key(&harness, .Left)
	testing.expect_value(t, dt.focused(&harness).label, "Edit")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Undo")

	dt.key(&harness, .Left)
	testing.expect_value(t, dt.focused(&harness).label, "New")

	dt.key(&harness, .Escape)
	testing.expect_value(t, dt.focused(&harness).label, "File")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "closed")
}

@(test)
menu_typeahead_from_pointer_open :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	dt.type(&harness, "p")
	testing.expect(t, dt.focused(&harness).label == "Paste", "typeahead focuses Paste")

	dt.advance(&harness, 1)
	dt.type(&harness, "c")
	testing.expect(t, dt.focused(&harness).label == "Copy", "typeahead focuses Copy")

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.last, "copy")
}

@(test)
click_handler_change_is_rerun :: proc(t: ^testing.T) {
	App :: struct {
		items: [dynamic]string,
	}
	app :: proc(ui: ^doui.Context, data: rawptr) {
		state := (^App)(data)
		if doui.column(ui, {}) {
			for item, item_idx in state.items {
				if doui.button(ui, item, {key = u64(item_idx)}).clicked {
					ordered_remove(&state.items, item_idx)
				}
			}
		}
	}

	state: App
	defer delete(state.items)

	append(&state.items, "a", "b", "c")
	harness: dt.Harness
	dt.start(&harness, app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "c")
	testing.expect(t, !dt.has(&harness, .Button, "c"), "removed row is gone from the tree")
	testing.expect(t, dt.has(&harness, .Button, "b"), "other rows stay")
}

@(test)
submenu_pick_restores_root_trigger :: proc(t: ^testing.T) {
	state: M_App
	harness: dt.Harness
	dt.start(&harness, m_app, &state)
	defer dt.stop(&harness)

	dt.click_on(&harness, .Button, "Actions")
	dt.type(&harness, "s")
	dt.key(&harness, .Right)
	testing.expect(t, dt.focused(&harness).label == "Email", "submenu focused")

	dt.key(&harness, .Enter)
	testing.expect_value(t, state.last, "email")
	testing.expect(t, !dt.has(&harness, .Menu, ""), "menus closed")
	testing.expect(t, dt.focused(&harness).label == "Actions", "focus back on Actions")
}
