package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

FRUITS := [?]string {
	"Apple",
	"Banana",
	"Blueberry",
	"Cherry",
	"Grape",
	"Lemon",
	"Mango",
	"Orange",
	"Peach",
	"Pear",
	"Plum",
	"Strawberry",
}

L_App :: struct {
	list:   int,
	select: int,
	combo:  int,
	query:  strings.Builder,
	rows:   int,
}

l_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^L_App)(data)
	if dui.row(ui, {padding = dui.all(20), gap = 20, width = dui.grow(), height = dui.grow()}) {
		if dui.column(ui, {gap = 10, width = dui.fixed(220)}) {
			if dui.listbox(ui, &state.list, {label = "Fruit list", height = dui.fixed(150)}) {
				for fruit in FRUITS {
					dui.option(ui, fruit)
				}
			}
			dui.select(
				ui,
				&state.select,
				FRUITS[:],
				{label = "Fruit select", placeholder = "Pick one"},
			)
			dui.combobox(
				ui,
				&state.query,
				&state.combo,
				FRUITS[:],
				{label = "Fruit search", placeholder = "Search"},
			)
		}
		if dui.scroll(
			ui,
			{
				width = dui.fixed(240),
				height = dui.fixed(200),
				role = .Scroll_Area,
				label = "Rows",
				border = LIGHT_BORDER,
				border_width = 1,
			},
		) {
			for row_idx in 0 ..< state.rows {
				dui.scope(ui, row_idx)
				dui.button(ui, fmt.tprintf("Row %d", row_idx), {width = dui.grow()})
			}
		}
	}
}

@(private)
l_setup :: proc(harness: ^dt.Harness, state: ^L_App) {
	state.query = strings.builder_make()
	state.select = -1
	state.combo = -1
	state.rows = 30
	dt.start(harness, l_app, state)
}

@(test)
listbox_keyboard_selection :: proc(t: ^testing.T) {
	state: L_App
	harness: dt.Harness
	l_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	dt.click_on(&harness, .Option, "Banana")
	testing.expect_value(t, state.list, 1)

	dt.key(&harness, .Down)
	testing.expect_value(t, state.list, 2)

	dt.key(&harness, .End)
	testing.expect_value(t, state.list, 11)

	strawberry := dt.find(&harness, .Option, "Strawberry")
	listbox_node := dt.find(&harness, .Listbox, "Fruit list")
	strawberry_inside :=
		strawberry.rect.y + strawberry.rect.h <= listbox_node.rect.y + listbox_node.rect.h + 0.5
	testing.expect(t, strawberry_inside && strawberry.rect.h > 20, "scrolled into view")

	dt.paste_text(&harness, "m")
	testing.expect_value(t, state.list, 6)

	dt.key(&harness, .Tab, {.Shift})
	dt.key(&harness, .Tab)
	testing.expect_value(t, dt.focused(&harness).label, "Mango")
}

@(test)
select_mouse_and_keyboard :: proc(t: ^testing.T) {
	state: L_App
	harness: dt.Harness
	l_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	testing.expect_value(t, dt.find(&harness, .Combobox, "Fruit select").value, "Pick one")

	dt.click_on(&harness, .Combobox, "Fruit select")
	testing.expect(t, .Expanded in dt.find(&harness, .Combobox, "Fruit select").states, "expanded")

	dt.click_in(&harness, .Listbox, "Fruit select", .Option, "Cherry")
	testing.expect_value(t, state.select, 3)
	testing.expect(t, !dt.has(&harness, .Listbox, "Fruit select"), "closed")
	testing.expect_value(t, dt.focused(&harness).label, "Fruit select")

	dt.key(&harness, .Down)
	testing.expect_value(t, dt.focused(&harness).label, "Cherry")

	dt.key(&harness, .Down)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.select, 4)
	testing.expect_value(t, dt.focused(&harness).label, "Fruit select")

	dt.key(&harness, .Space)
	dt.key(&harness, .Escape)
	testing.expect_value(t, state.select, 4)
	testing.expect(t, !dt.has(&harness, .Listbox, "Fruit select"), "escape closes")

	dt.paste_text(&harness, "p")
	testing.expect_value(t, state.select, 8)

	dt.paste_text(&harness, "p")
	testing.expect_value(t, state.select, 9)
	testing.expect_value(t, dt.find(&harness, .Combobox, "Fruit select").value, "Pear")
}

@(test)
combobox_filter_and_commit :: proc(t: ^testing.T) {
	state: L_App
	harness: dt.Harness
	l_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	dt.click_on(&harness, .Combobox, "Fruit search")
	dt.type(&harness, "berr")
	testing.expect(
		t,
		dt.has_in(&harness, .Listbox, "Fruit search", .Option, "Blueberry"),
		"blueberry shown",
	)
	testing.expect(
		t,
		dt.has_in(&harness, .Listbox, "Fruit search", .Option, "Strawberry"),
		"strawberry shown",
	)
	testing.expect(
		t,
		!dt.has_in(&harness, .Listbox, "Fruit search", .Option, "Apple"),
		"apple filtered",
	)

	combobox := dt.find(&harness, .Combobox, "Fruit search")
	testing.expect(t, combobox.active != 0, "active descendant")
	testing.expect_value(t, dt.focused(&harness).label, "Fruit search")

	dt.key(&harness, .Down)
	dt.key(&harness, .Enter)
	testing.expect_value(t, state.combo, 11)
	testing.expect_value(t, strings.to_string(state.query), "Strawberry")
	testing.expect(t, !dt.has(&harness, .Listbox, "Fruit search"), "closed")

	dt.key(&harness, .Down)
	testing.expect(
		t,
		dt.has_in(&harness, .Listbox, "Fruit search", .Option, "Apple"),
		"all shown when query matches selection",
	)

	dt.click_in(&harness, .Listbox, "Fruit search", .Option, "Grape")
	testing.expect_value(t, state.combo, 4)
	testing.expect_value(t, strings.to_string(state.query), "Grape")
	testing.expect_value(t, dt.focused(&harness).label, "Fruit search")

	dt.key(&harness, .A, {.Cmd})
	dt.type(&harness, "zzz")
	testing.expect(t, dt.has(&harness, .Static_Text, "No results"), "empty state")

	dt.key(&harness, .Escape)
	testing.expect(t, !dt.has(&harness, .Static_Text, "No results"), "escape closes")
}

@(test)
scroll_wheel_keyboard_scrollbar :: proc(t: ^testing.T) {
	state: L_App
	harness: dt.Harness
	l_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	area := dt.find(&harness, .Scroll_Area, "Rows")
	first_row := dt.find(&harness, .Button, "Row 0")
	dt.wheel(&harness, dt.center(area), {0, -100})
	scrolled_first_row := dt.find(&harness, .Button, "Row 0")
	scrolled_away :=
		scrolled_first_row.rect.h == 0 || scrolled_first_row.rect.y < first_row.rect.y - 50
	testing.expect(t, scrolled_away, "wheel scrolled")

	dt.wheel(&harness, dt.center(area), {0, 100000})
	testing.expect_value(t, dt.find(&harness, .Button, "Row 0").rect.y, first_row.rect.y)

	dt.click_on(&harness, .Button, "Row 0")
	for _ in 0 ..< 12 {
		dt.key(&harness, .Tab)
	}

	focused := dt.focused(&harness)
	testing.expect_value(t, focused.label, "Row 12")
	focused_inside := focused.rect.y + focused.rect.h <= area.rect.y + area.rect.h
	testing.expect(t, focused.rect.h > 30 && focused_inside, "focused row visible")

	dt.wheel(&harness, dt.center(area), {0, 100000})
	dt.move(&harness, dt.center(area))
	bar_x := area.rect.x + area.rect.w - 6
	dt.drag(&harness, {bar_x, area.rect.y + 10}, {bar_x, area.rect.y + area.rect.h + 50})
	last_row := dt.find(&harness, .Button, "Row 29")
	last_row_inside := last_row.rect.y + last_row.rect.h <= area.rect.y + area.rect.h + 1
	testing.expect(t, last_row.rect.h > 30 && last_row_inside, "thumb drag reaches end")

	state.rows = 2
	dt.advance(&harness, 0.1)
	testing.expect_value(t, dt.find(&harness, .Button, "Row 0").rect.y, first_row.rect.y)
}

@(test)
scroll_wheel_smooth :: proc(t: ^testing.T) {
	state: L_App
	harness: dt.Harness
	l_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		strings.builder_destroy(&state.query)
	}

	harness.ui.styles.motion = 1
	area := dt.find(&harness, .Scroll_Area, "Rows")
	start_y := dt.find(&harness, .Button, "Row 9").rect.y

	dt.wheel(&harness, dt.center(area), {0, -60})
	first_step_y := dt.find(&harness, .Button, "Row 9").rect.y
	testing.expect(
		t,
		first_step_y < start_y && first_step_y > start_y - 60,
		"first frame moves part of the way",
	)
	testing.expect(t, harness.out.wake_at > harness.time, "keeps animating")

	previous_y := first_step_y
	for _ in 0 ..< 8 {
		dt.advance(&harness, 1.0 / 120)
		row_y := dt.find(&harness, .Button, "Row 9").rect.y
		testing.expect(t, row_y <= previous_y, "moves one way")
		previous_y = row_y
	}

	dt.advance(&harness, 1)
	testing.expect_value(t, dt.find(&harness, .Button, "Row 9").rect.y, start_y - 60)

	dt.advance(&harness, 2)
	testing.expect_value(t, harness.out.wake_at, 0)
}
