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
	s := (^M_App)(data)
	if doui.column(ui, {padding = doui.all(20), gap = 10, width = doui.grow()}) {
		if doui.menubar(ui) {
			if doui.menubar_menu(ui, "File") {
				if doui.menu_item(ui, "New", {shortcut = "⌘N"}) do s.last = "file.new"
				if doui.menu_item(ui, "Open") do s.last = "file.open"
			}
			if doui.menubar_menu(ui, "Edit") {
				if doui.menu_item(ui, "Undo") do s.last = "edit.undo"
				if doui.menu_item(ui, "Redo") do s.last = "edit.redo"
			}
			if doui.menubar_menu(ui, "View") {
				if doui.menu_check(ui, "Grid", &s.grid) do s.last = "view.grid"
			}
		}
		r := doui.menu_button(ui, "Actions")
		if doui.menu(ui, r) {
			if doui.menu_item(ui, "Copy") do s.last = "copy"
			if doui.menu_item(ui, "Cut") do s.last = "cut"
			if doui.menu_item(ui, "Delete", {disabled = true}) do s.last = "delete"
			doui.menu_separator(ui)
			if doui.submenu(ui, "Share") {
				if doui.menu_item(ui, "Email") do s.last = "email"
				if doui.menu_item(ui, "Messages") do s.last = "messages"
			}
			if doui.menu_item(ui, "Paste") do s.last = "paste"
		}
		if doui.box(ui, {width = doui.fixed(300), height = doui.fixed(300), fill = ui.theme.muted, role = .Group, label = "Canvas"}) {
		}
		if doui.context_menu(ui) {
			if doui.menu_item(ui, "Inspect") do s.last = "inspect"
			if doui.menu_item(ui, "Reload") do s.last = "reload"
		}
		if doui.button(ui, "Outside").clicked do s.outside += 1
	}
}

@(test)
dropdown_menu_keyboard :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	testing.expect(t, dt.has(&h, .Menu, ""), "menu open")
	testing.expect(t, .Expanded in dt.find(&h, .Button, "Actions").states, "expanded")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Copy")
	dt.key(&h, .Down)
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Share")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Paste")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Copy")
	dt.paste_text(&h, "p")
	testing.expect_value(t, dt.focused(&h).label, "Paste")
	dt.key(&h, .Enter)
	testing.expect_value(t, s.last, "paste")
	testing.expect(t, !dt.has(&h, .Menu, ""), "closed")
	testing.expect_value(t, dt.focused(&h).label, "Actions")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Copy")
	dt.key(&h, .Escape)
	testing.expect(t, !dt.has(&h, .Menu, ""), "escape closes")
	testing.expect_value(t, dt.focused(&h).label, "Actions")
}

@(test)
submenu_keyboard_and_hover :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	dt.key(&h, .Down)
	dt.key(&h, .Down)
	dt.key(&h, .Down)
	dt.key(&h, .Right)
	testing.expect_value(t, dt.focused(&h).label, "Email")
	testing.expect(t, .Expanded in dt.find(&h, .Menu_Item, "Share").states, "share expanded")
	dt.key(&h, .Left)
	testing.expect_value(t, dt.focused(&h).label, "Share")
	testing.expect(t, !dt.has(&h, .Menu_Item, "Email"), "submenu closed")
	dt.hover_on(&h, .Menu_Item, "Share")
	testing.expect(t, dt.has(&h, .Menu_Item, "Email"), "hover opens submenu")
	email := dt.find(&h, .Menu_Item, "Email")
	share := dt.find(&h, .Menu_Item, "Share")
	testing.expect(t, email.rect.x >= share.rect.x + share.rect.w - 8, "submenu to the right")
	dt.click_on(&h, .Menu_Item, "Messages")
	testing.expect_value(t, s.last, "messages")
	testing.expect(t, !dt.has(&h, .Menu, ""), "all menus closed")
}

@(test)
submenu_safe_triangle :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	dt.hover_on(&h, .Menu_Item, "Share")
	share := dt.find(&h, .Menu_Item, "Share")
	paste := dt.find(&h, .Menu_Item, "Paste")
	start := doui.Vec2{share.rect.x + share.rect.w - 30, share.rect.y + share.rect.h / 2}
	dt.move(&h, start)
	dt.move(&h, {share.rect.x + share.rect.w - 6, paste.rect.y + 4})
	testing.expect(t, dt.has(&h, .Menu_Item, "Email"), "submenu stays open inside triangle")
	dt.advance(&h, 0.5)
	testing.expect(t, !dt.has(&h, .Menu_Item, "Email"), "closes after grace period")
	testing.expect_value(t, dt.focused(&h).label, "Paste")
}

@(test)
menu_click_outside_is_consumed :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	dt.click_on(&h, .Button, "Outside")
	testing.expect(t, !dt.has(&h, .Menu, ""), "closed")
	testing.expect_value(t, s.outside, 0)
	dt.click_on(&h, .Button, "Outside")
	testing.expect_value(t, s.outside, 1)
	dt.click_on(&h, .Button, "Actions")
	dt.click_on(&h, .Menu_Item, "Delete")
	testing.expect_value(t, s.last, "")
}

@(test)
context_menu_right_click :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	c := dt.find(&h, .Group, "Canvas")
	p := doui.Vec2{c.rect.x + 40, c.rect.y + 30}
	dt.click(&h, p, .Right)
	testing.expect(t, dt.has(&h, .Menu_Item, "Inspect"), "context menu open")
	m := dt.find(&h, .Menu, "")
	testing.expect(t, abs(m.rect.x - p.x) < 1 && m.rect.y >= p.y, "opens at pointer")
	dt.key(&h, .Down)
	dt.key(&h, .Down)
	dt.key(&h, .Enter)
	testing.expect_value(t, s.last, "reload")
}

@(test)
menubar_navigation :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Menu_Item, "File")
	testing.expect(t, dt.has(&h, .Menu_Item, "New"), "file open")
	dt.hover_on(&h, .Menu_Item, "Edit")
	testing.expect(t, dt.has(&h, .Menu_Item, "Undo"), "hover switches")
	testing.expect(t, !dt.has(&h, .Menu_Item, "New"), "file closed")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Undo")
	dt.key(&h, .Right)
	testing.expect(t, dt.has(&h, .Menu_Item, "Grid"), "right moves to View")
	testing.expect_value(t, dt.focused(&h).label, "Grid")
	dt.key(&h, .Enter)
	testing.expect(t, s.grid, "grid toggled")
	testing.expect_value(t, s.last, "view.grid")
	testing.expect_value(t, dt.focused(&h).label, "View")
	dt.key(&h, .Left)
	testing.expect_value(t, dt.focused(&h).label, "Edit")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Undo")
	dt.key(&h, .Left)
	testing.expect_value(t, dt.focused(&h).label, "New")
	dt.key(&h, .Escape)
	testing.expect_value(t, dt.focused(&h).label, "File")
	testing.expect(t, !dt.has(&h, .Menu, ""), "closed")
}

@(test)
menu_typeahead_from_pointer_open :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	dt.type(&h, "p")
	testing.expect(t, dt.focused(&h).label == "Paste", "typeahead focuses Paste")
	dt.advance(&h, 1)
	dt.type(&h, "c")
	testing.expect(t, dt.focused(&h).label == "Copy", "typeahead focuses Copy")
	dt.key(&h, .Enter)
	testing.expect_value(t, s.last, "copy")
}

@(test)
click_handler_change_is_rerun :: proc(t: ^testing.T) {
	App :: struct {
		items: [dynamic]string,
	}
	app :: proc(ui: ^doui.Context, data: rawptr) {
		s := (^App)(data)
		if doui.column(ui, {}) {
			for it, k in s.items {
				if doui.button(ui, it, {key = u64(k)}).clicked {
					ordered_remove(&s.items, k)
				}
			}
		}
	}
	s: App
	defer delete(s.items)
	append(&s.items, "a", "b", "c")
	h: dt.Harness
	dt.start(&h, app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "c")
	testing.expect(t, !dt.has(&h, .Button, "c"), "removed row is gone from the tree")
	testing.expect(t, dt.has(&h, .Button, "b"), "other rows stay")
}

@(test)
submenu_pick_restores_root_trigger :: proc(t: ^testing.T) {
	s: M_App
	h: dt.Harness
	dt.start(&h, m_app, &s)
	defer dt.stop(&h)
	dt.click_on(&h, .Button, "Actions")
	dt.type(&h, "s")
	dt.key(&h, .Right)
	testing.expect(t, dt.focused(&h).label == "Email", "submenu focused")
	dt.key(&h, .Enter)
	testing.expect_value(t, s.last, "email")
	testing.expect(t, !dt.has(&h, .Menu, ""), "menus closed")
	testing.expect(t, dt.focused(&h).label == "Actions", "focus back on Actions")
}
