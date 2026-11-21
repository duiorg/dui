package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

FRUITS := [?]string{"Apple", "Banana", "Blueberry", "Cherry", "Grape", "Lemon", "Mango", "Orange", "Peach", "Pear", "Plum", "Strawberry"}

L_App :: struct {
	lb:    int,
	sel:   int,
	combo: int,
	q:     strings.Builder,
	rows:  int,
}

l_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^L_App)(data)
	if doui.row(ui, {padding = doui.all(20), gap = 20, width = doui.grow(), height = doui.grow()}) {
		if doui.column(ui, {gap = 10, width = doui.fixed(220)}) {
			if doui.listbox(ui, &s.lb, {label = "Fruit list", height = doui.fixed(150)}) {
				for f in FRUITS do doui.option(ui, f)
			}
			doui.select(ui, &s.sel, FRUITS[:], {label = "Fruit select", placeholder = "Pick one"})
			doui.combobox(ui, &s.q, &s.combo, FRUITS[:], {label = "Fruit search", placeholder = "Search"})
		}
		if doui.scroll(ui, {width = doui.fixed(240), height = doui.fixed(200), role = .Scroll_Area, label = "Rows", border = ui.theme.border, border_width = 1}) {
			for k in 0 ..< s.rows {
				doui.scope(ui, k)
				doui.button(ui, fmt.tprintf("Row %d", k), {width = doui.grow()})
			}
		}
	}
}

@(private)
l_setup :: proc(h: ^dt.Harness, s: ^L_App) {
	s.q = strings.builder_make()
	s.sel = -1
	s.combo = -1
	s.rows = 30
	dt.start(h, l_app, s)
}

@(test)
listbox_keyboard_selection :: proc(t: ^testing.T) {
	s: L_App
	h: dt.Harness
	l_setup(&h, &s)
	defer {dt.stop(&h); strings.builder_destroy(&s.q)}
	dt.click_on(&h, .Option, "Banana")
	testing.expect_value(t, s.lb, 1)
	dt.key(&h, .Down)
	testing.expect_value(t, s.lb, 2)
	dt.key(&h, .End)
	testing.expect_value(t, s.lb, 11)
	sb := dt.find(&h, .Option, "Strawberry")
	lb := dt.find(&h, .Listbox, "Fruit list")
	testing.expect(t, sb.rect.y + sb.rect.h <= lb.rect.y + lb.rect.h + 0.5 && sb.rect.h > 20, "scrolled into view")
	dt.paste_text(&h, "m")
	testing.expect_value(t, s.lb, 6)
	dt.key(&h, .Tab, {.Shift})
	dt.key(&h, .Tab)
	testing.expect_value(t, dt.focused(&h).label, "Mango")
}

@(test)
select_mouse_and_keyboard :: proc(t: ^testing.T) {
	s: L_App
	h: dt.Harness
	l_setup(&h, &s)
	defer {dt.stop(&h); strings.builder_destroy(&s.q)}
	testing.expect_value(t, dt.find(&h, .Combobox, "Fruit select").value, "Pick one")
	dt.click_on(&h, .Combobox, "Fruit select")
	testing.expect(t, .Expanded in dt.find(&h, .Combobox, "Fruit select").states, "expanded")
	dt.click_in(&h, .Listbox, "Fruit select", .Option, "Cherry")
	testing.expect_value(t, s.sel, 3)
	testing.expect(t, !dt.has(&h, .Listbox, "Fruit select"), "closed")
	testing.expect_value(t, dt.focused(&h).label, "Fruit select")
	dt.key(&h, .Down)
	testing.expect_value(t, dt.focused(&h).label, "Cherry")
	dt.key(&h, .Down)
	dt.key(&h, .Enter)
	testing.expect_value(t, s.sel, 4)
	testing.expect_value(t, dt.focused(&h).label, "Fruit select")
	dt.key(&h, .Space)
	dt.key(&h, .Escape)
	testing.expect_value(t, s.sel, 4)
	testing.expect(t, !dt.has(&h, .Listbox, "Fruit select"), "escape closes")
	dt.paste_text(&h, "p")
	testing.expect_value(t, s.sel, 8)
	dt.paste_text(&h, "p")
	testing.expect_value(t, s.sel, 9)
	testing.expect_value(t, dt.find(&h, .Combobox, "Fruit select").value, "Pear")
}

@(test)
combobox_filter_and_commit :: proc(t: ^testing.T) {
	s: L_App
	h: dt.Harness
	l_setup(&h, &s)
	defer {dt.stop(&h); strings.builder_destroy(&s.q)}
	dt.click_on(&h, .Combobox, "Fruit search")
	dt.type(&h, "berr")
	testing.expect(t, dt.has_in(&h, .Listbox, "Fruit search", .Option, "Blueberry"), "blueberry shown")
	testing.expect(t, dt.has_in(&h, .Listbox, "Fruit search", .Option, "Strawberry"), "strawberry shown")
	testing.expect(t, !dt.has_in(&h, .Listbox, "Fruit search", .Option, "Apple"), "apple filtered")
	cb := dt.find(&h, .Combobox, "Fruit search")
	testing.expect(t, cb.active != 0, "active descendant")
	testing.expect_value(t, dt.focused(&h).label, "Fruit search")
	dt.key(&h, .Down)
	dt.key(&h, .Enter)
	testing.expect_value(t, s.combo, 11)
	testing.expect_value(t, strings.to_string(s.q), "Strawberry")
	testing.expect(t, !dt.has(&h, .Listbox, "Fruit search"), "closed")
	dt.key(&h, .Down)
	testing.expect(t, dt.has_in(&h, .Listbox, "Fruit search", .Option, "Apple"), "all shown when query matches selection")
	dt.click_in(&h, .Listbox, "Fruit search", .Option, "Grape")
	testing.expect_value(t, s.combo, 4)
	testing.expect_value(t, strings.to_string(s.q), "Grape")
	testing.expect_value(t, dt.focused(&h).label, "Fruit search")
	dt.key(&h, .A, {.Cmd})
	dt.type(&h, "zzz")
	testing.expect(t, dt.has(&h, .Static_Text, "No results"), "empty state")
	dt.key(&h, .Escape)
	testing.expect(t, !dt.has(&h, .Static_Text, "No results"), "escape closes")
}

@(test)
scroll_wheel_keyboard_scrollbar :: proc(t: ^testing.T) {
	s: L_App
	h: dt.Harness
	l_setup(&h, &s)
	defer {dt.stop(&h); strings.builder_destroy(&s.q)}
	area := dt.find(&h, .Scroll_Area, "Rows")
	r0 := dt.find(&h, .Button, "Row 0")
	dt.wheel(&h, dt.center(area), {0, -100})
	r0b := dt.find(&h, .Button, "Row 0")
	testing.expect(t, r0b.rect.h == 0 || r0b.rect.y < r0.rect.y - 50, "wheel scrolled")
	dt.wheel(&h, dt.center(area), {0, 100000})
	testing.expect_value(t, dt.find(&h, .Button, "Row 0").rect.y, r0.rect.y)
	dt.click_on(&h, .Button, "Row 0")
	for _ in 0 ..< 12 do dt.key(&h, .Tab)
	f := dt.focused(&h)
	testing.expect_value(t, f.label, "Row 12")
	testing.expect(t, f.rect.h > 30 && f.rect.y + f.rect.h <= area.rect.y + area.rect.h, "focused row visible")
	dt.wheel(&h, dt.center(area), {0, 100000})
	dt.move(&h, dt.center(area))
	bar_x := area.rect.x + area.rect.w - 6
	dt.drag(&h, {bar_x, area.rect.y + 10}, {bar_x, area.rect.y + area.rect.h + 50})
	last := dt.find(&h, .Button, "Row 29")
	testing.expect(t, last.rect.h > 30 && last.rect.y + last.rect.h <= area.rect.y + area.rect.h + 1, "thumb drag reaches end")
	s.rows = 2
	dt.advance(&h, 0.1)
	testing.expect_value(t, dt.find(&h, .Button, "Row 0").rect.y, r0.rect.y)
}

@(test)
scroll_wheel_smooth :: proc(t: ^testing.T) {
	s: L_App
	h: dt.Harness
	l_setup(&h, &s)
	defer {dt.stop(&h); strings.builder_destroy(&s.q)}
	h.ui.theme.motion = 0.15
	area := dt.find(&h, .Scroll_Area, "Rows")
	r0 := dt.find(&h, .Button, "Row 9").rect.y
	dt.wheel(&h, dt.center(area), {0, -60})
	y1 := dt.find(&h, .Button, "Row 9").rect.y
	testing.expect(t, y1 < r0 && y1 > r0 - 60, "first frame moves part of the way")
	testing.expect(t, h.out.wake_at > h.time, "keeps animating")
	prev := y1
	for _ in 0 ..< 8 {
		dt.advance(&h, 1.0 / 120)
		y := dt.find(&h, .Button, "Row 9").rect.y
		testing.expect(t, y <= prev, "moves one way")
		prev = y
	}
	dt.advance(&h, 1)
	testing.expect_value(t, dt.find(&h, .Button, "Row 9").rect.y, r0 - 60)
	dt.advance(&h, 2)
	testing.expect_value(t, h.out.wake_at, 0)
}
