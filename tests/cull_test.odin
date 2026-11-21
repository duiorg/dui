package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:testing"

Cull_App :: struct {
	count:   int,
	buttons: bool,
	off:     bool,
	mark:    int,
	next:    int,
}

Cull_Mark :: struct {
	v: int,
}

cull_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Cull_App)(data)
	ui.cull_disabled = s.off
	if doui.scroll(ui, {width = doui.grow(), height = doui.fixed(300), role = .Scroll_Area, label = "List"}) {
		for k in 0 ..< s.count {
			if doui.column(ui, {key = u64(k), width = doui.grow(), padding = doui.all(4)}) {
				if s.buttons {
					doui.button(ui, fmt.tprintf("Btn %d", k), {key = u64(k)})
				} else {
					doui.text(ui, fmt.tprintf("Item %d says something long enough to wrap when the window gets narrow", k), {key = u64(k), width = doui.grow()})
				}
				if k == 3 {
					m := doui.state(ui, Cull_Mark)
					if m.v == 0 {
						s.next += 1
						m.v = s.next
					}
					s.mark = m.v
				}
			}
		}
	}
}

cull_item :: proc(h: ^dt.Harness, k: int) -> doui.A11y_Node {
	return dt.find(h, .Static_Text, fmt.tprintf("Item %d says something long enough to wrap when the window gets narrow", k))
}

@(test)
cull_skips_offscreen :: proc(t: ^testing.T) {
	s := Cull_App {
		count = 400,
	}
	h: dt.Harness
	dt.start(&h, cull_app, &s)
	defer dt.stop(&h)
	dt.advance(&h, 0.1)
	testing.expect(t, doui.culled_count(&h.ui) > 300, "most rows skipped")
	testing.expect(t, len(h.ui.nodes) < s.count + 100, "skipped rows are single placeholder nodes")
	area := dt.find(&h, .Scroll_Area, "List")
	dt.wheel(&h, dt.center(area), {0, -6000})
	a := cull_item(&h, 230)
	s.off = true
	dt.advance(&h, 0.1)
	testing.expect_value(t, doui.culled_count(&h.ui), 0)
	b := cull_item(&h, 230)
	testing.expect_value(t, a.rect, b.rect)
}

@(test)
cull_keeps_state :: proc(t: ^testing.T) {
	s := Cull_App {
		count = 400,
	}
	h: dt.Harness
	dt.start(&h, cull_app, &s)
	defer dt.stop(&h)
	first := s.mark
	area := dt.find(&h, .Scroll_Area, "List")
	dt.wheel(&h, dt.center(area), {0, -8000})
	dt.advance(&h, 0.5)
	dt.wheel(&h, dt.center(area), {0, 100000})
	testing.expect_value(t, s.mark, first)
	testing.expect_value(t, s.next, 1)
}

@(test)
cull_resize_matches_full_layout :: proc(t: ^testing.T) {
	a := Cull_App {
		count = 300,
	}
	b := Cull_App {
		count = 300,
		off   = true,
	}
	ha, hb: dt.Harness
	dt.start(&ha, cull_app, &a)
	dt.start(&hb, cull_app, &b)
	defer {dt.stop(&ha); dt.stop(&hb)}
	for h in ([]^dt.Harness{&ha, &hb}) {
		area := dt.find(h, .Scroll_Area, "List")
		dt.wheel(h, dt.center(area), {0, -5000})
		h.size = {260, 600}
		dt.advance(h, 0.1)
	}
	testing.expect(t, doui.culled_count(&ha.ui) > 0, "still skipping after resize")
	for k in 0 ..< 300 {
		if !dt.has(&hb, .Static_Text, fmt.tprintf("Item %d says something long enough to wrap when the window gets narrow", k)) do continue
		ra := cull_item(&hb, k).rect
		if ra.h == 0 do continue
		testing.expect_value(t, cull_item(&ha, k).rect, ra)
		break
	}
}

@(test)
cull_tab_reaches_skipped_rows :: proc(t: ^testing.T) {
	s := Cull_App {
		count   = 200,
		buttons = true,
	}
	h: dt.Harness
	dt.start(&h, cull_app, &s)
	defer dt.stop(&h)
	dt.advance(&h, 0.1)
	dt.click_on(&h, .Button, "Btn 0")
	for _ in 0 ..< 40 do dt.key(&h, .Tab)
	f := dt.focused(&h)
	testing.expect_value(t, f.label, "Btn 40")
	area := dt.find(&h, .Scroll_Area, "List")
	testing.expect(t, f.rect.h > 0 && f.rect.y >= area.rect.y && f.rect.y + f.rect.h <= area.rect.y + area.rect.h + 1, "focused row visible")
}

@(test)
cull_thumb_drag_builds_visible_rows :: proc(t: ^testing.T) {
	s := Cull_App {
		count = 2000,
	}
	h: dt.Harness
	dt.start(&h, cull_app, &s)
	defer dt.stop(&h)
	area := dt.find(&h, .Scroll_Area, "List")
	x := area.rect.x + area.rect.w - 6
	dt.move(&h, {x, area.rect.y + 10})
	dt.press(&h, {x, area.rect.y + 10})
	for k in 1 ..= 40 {
		dt.move(&h, {x, area.rect.y + 10 + f32(k) * 6})
		testing.expect_value(t, len(h.ui.uncull), 0)
	}
	st := doui.scroll_state(&h.ui, area.id)
	testing.expect(t, st.offset.y > 1000, "thumb drag scrolls")
	dt.release(&h, {x, area.rect.y + 250})
}
