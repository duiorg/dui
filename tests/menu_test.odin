package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

M_App :: struct {
	last:    string,
	grid:    bool,
	outside: int,
}

m_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^M_App)(data)
	if dui.column(ui, {padding = dui.all(20), gap = 10, width = dui.grow()}) {
		if dui.menubar(ui) {
			if dui.menubar_menu(ui, "File") {
				if dui.menu_item(ui, "New", {shortcut = "⌘N"}) {
					state.last = "file.new"
				}
				if dui.menu_item(ui, "Open") {
					state.last = "file.open"
				}
			}
			if dui.menubar_menu(ui, "Edit") {
				if dui.menu_item(ui, "Undo") {
					state.last = "edit.undo"
				}
				if dui.menu_item(ui, "Redo") {
					state.last = "edit.redo"
				}
			}
			if dui.menubar_menu(ui, "View") {
				if dui.menu_check(ui, "Grid", &state.grid) {
					state.last = "view.grid"
				}
			}
		}
		actions := dui.menu_button(ui, "Actions")
		if dui.menu(ui, actions) {
			if dui.menu_item(ui, "Copy") {
				state.last = "copy"
			}
			if dui.menu_item(ui, "Cut") {
				state.last = "cut"
			}
			if dui.menu_item(ui, "Delete", {disabled = true}) {
				state.last = "delete"
			}
			dui.menu_separator(ui)
			if dui.submenu(ui, "Share") {
				if dui.menu_item(ui, "Email") {
					state.last = "email"
				}
				if dui.menu_item(ui, "Messages") {
					state.last = "messages"
				}
			}
			if dui.menu_item(ui, "Paste") {
				state.last = "paste"
			}
		}
		if dui.box(
			ui,
			{
				width = dui.fixed(300),
				height = dui.fixed(300),
				fill = LIGHT_MUTED,
				role = .Group,
				label = "Canvas",
			},
		) {
		}
		if dui.context_menu(ui) {
			if dui.menu_item(ui, "Inspect") {
				state.last = "inspect"
			}
			if dui.menu_item(ui, "Reload") {
				state.last = "reload"
			}
		}
		if dui.button(ui, "Outside").clicked {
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
	dt.advance(&harness, 0.25)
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
	dt.advance(&harness, 0.25)
	share := dt.find(&harness, .Menu_Item, "Share")
	paste := dt.find(&harness, .Menu_Item, "Paste")
	start := dui.Vec2{share.rect.x + share.rect.w - 30, share.rect.y + share.rect.h / 2}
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
	click_pos := dui.Vec2{canvas.rect.x + 40, canvas.rect.y + 30}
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
	app :: proc(ui: ^dui.UI, data: rawptr) {
		state := (^App)(data)
		if dui.column(ui, {}) {
			for item, item_idx in state.items {
				if dui.button(ui, item, {key = u64(item_idx)}).clicked {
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

@(test)
menu_shortcut_follows_platform :: proc(t: ^testing.T) {
	for platform in ([?]dui.Platform{.Mac, .Linux}) {
		state: M_App
		harness: dt.Harness
		dt.start(&harness, m_app, &state, platform = platform)

		dt.click_on(&harness, .Menu_Item, "File")
		shown := dt.find(&harness, .Menu_Item, "New").shortcut
		primary := dui.Mod.Cmd
		if platform == .Linux {
			testing.expect_value(t, shown, "Ctrl+N")
			// ⌘ means the primary modifier there, never the Super key.
			dt.key(&harness, .N, {.Cmd})
			testing.expect_value(t, state.last, "")
			primary = .Ctrl
		} else {
			testing.expect_value(t, shown, "⌘N")
		}
		dt.key(&harness, .N, {primary})
		testing.expect_value(t, state.last, "file.new")

		dt.stop(&harness)
	}
}

// A menu placed by another box still belongs to the button that opens it.
@(test)
menu_anchored_elsewhere_marks_its_button :: proc(t: ^testing.T) {
	app :: proc(ui: ^dui.UI, data: rawptr) {
		if dui.row(ui, {role = .Group, label = "Bar", width = dui.fixed(300)}) {
			bar := dui.current_id(ui)
			trigger := dui.menu_button(ui, "Options")
			if dui.menu(ui, trigger, {anchor = bar}) {
				_ = dui.menu_item(ui, "Rename")
			}
		}
	}

	harness: dt.Harness
	dt.start(&harness, app, nil, {400, 300}, .Windows)
	defer dt.stop(&harness)

	button := dt.find(&harness, .Button, "Options")
	testing.expect(t, .Has_Popup in button.states, "the button says it opens something")
	testing.expect(t, .Has_Popup not_in dt.find(&harness, .Group, "Bar").states, "the box doesn't")

	dt.a11y(&harness, button.id, .Press)
	dt.frame(&harness)
	testing.expect(t, .Expanded in dt.find(&harness, .Button, "Options").states, "and that it is open")
}
