package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Place_App :: struct {
	open:      bool,
	placement: dui.Placement,
	rows:      int,
}

place_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Place_App)(data)
	if dui.column(ui, {padding = {20, 230, 20, 0}}) {
		if dui.button(ui, "Open").clicked {
			state.open = !state.open
		}
		if dui.popover(ui, &state.open, {label = "Panel", placement = state.placement}) {
			for row_idx in 0 ..< state.rows {
				dui.scope(ui, row_idx)
				dui.text(ui, "Popover line")
			}
		}
		if dui.box(
			ui,
			{width = dui.fixed(200), height = dui.fixed(40), role = .Group, label = "Area"},
		) {}
		if dui.context_menu(ui) {
			dui.menu_item(ui, "Cut")
			dui.menu_item(ui, "Copy")
			dui.menu_item(ui, "Paste")
			dui.menu_item(ui, "Delete")
		}
	}
}

place_popover :: proc(placement: dui.Placement, rows: int) -> (popover, trigger: dui.A11y_Node) {
	state := Place_App {
		placement = placement,
		rows      = rows,
	}
	harness: dt.Harness
	dt.start(&harness, place_app, &state, {400, 300})
	defer dt.stop(&harness)
	dt.click_on(&harness, .Button, "Open")

	popover = dt.find(&harness, .Popover, "Panel")
	trigger = dt.find(&harness, .Button, "Open")
	return popover, trigger
}

@(test)
popover_placement_flip_or_shift :: proc(t: ^testing.T) {
	popover, trigger := place_popover(.Default, 6)
	testing.expect(t, popover.rect.y + popover.rect.h <= trigger.rect.y, "flips above")

	popover, trigger = place_popover(.Shift, 6)
	testing.expect(t, popover.rect.y + popover.rect.h <= 300 - 8 + 0.5, "fits in the window")
	testing.expect(
		t,
		popover.rect.y < trigger.rect.y + trigger.rect.h,
		"shifted up over the trigger",
	)
	testing.expect(t, popover.rect.y > trigger.rect.y - popover.rect.h, "keeps the side")

	popover, trigger = place_popover(.Flip_Shift, 6)
	testing.expect(
		t,
		popover.rect.y + popover.rect.h <= trigger.rect.y,
		"flips when the other side fits",
	)

	popover, trigger = place_popover(.Flip_Shift, 11)
	testing.expect(
		t,
		popover.rect.y + popover.rect.h <= 300 - 8 + 0.5,
		"shifts when neither side fits",
	)
	testing.expect(
		t,
		popover.rect.y + popover.rect.h > trigger.rect.y + trigger.rect.h,
		"keeps the side",
	)
}

@(test)
menu_placement_from_style :: proc(t: ^testing.T) {
	state: Place_App
	harness: dt.Harness
	dt.start(&harness, place_app, &state, {400, 300})
	defer dt.stop(&harness)

	area := dt.find(&harness, .Group, "Area")
	point := dui.Vec2{area.rect.x + 20, area.rect.y + 10}
	dt.click(&harness, point, .Right)
	menu := dt.find(&harness, .Menu, "")
	testing.expect(t, menu.rect.y + menu.rect.h <= point.y, "flips above the pointer")
	dt.key(&harness, .Escape)

	harness.ui.styles.menu.placement = .Shift
	harness.time += 1
	dt.click(&harness, point, .Right)
	menu = dt.find(&harness, .Menu, "")
	testing.expect(
		t,
		menu.rect.y < point.y && menu.rect.y + menu.rect.h > point.y,
		"shifted over the pointer",
	)
	testing.expect(t, menu.rect.y + menu.rect.h <= 300 - 8 + 0.5, "fits in the window")
}
