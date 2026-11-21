package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

Sel_App :: struct {
	count: int,
}

sel_line :: proc(k: int) -> string {
	return fmt.tprintf("Para %d has some words in it", k)
}

sel_app :: proc(ui: ^doui.Context, data: rawptr) {
	s := (^Sel_App)(data)
	if doui.scroll(ui, {width = doui.grow(), height = doui.fixed(300), role = .Scroll_Area, label = "Doc"}) {
		if doui.column(ui, {width = doui.grow(), select_text = true}) {
			for k in 0 ..< s.count {
				if doui.column(ui, {key = u64(k), width = doui.grow(), padding = doui.all(4)}) {
					spans := []doui.Span{{text = fmt.tprintf("Para %d ", k)}, {text = "has some words", style = {weight = .Bold}}, {text = " in it"}}
					doui.rich_text(ui, spans, {key = u64(k), width = doui.grow()})
				}
			}
		}
	}
}

sel_rect :: proc(h: ^dt.Harness, k: int) -> doui.Rect {
	return dt.find(h, .Static_Text, sel_line(k)).rect
}

@(test)
select_drag_across_paragraphs :: proc(t: ^testing.T) {
	s := Sel_App {
		count = 50,
	}
	h: dt.Harness
	dt.start(&h, sel_app, &s)
	defer dt.stop(&h)
	a := sel_rect(&h, 1)
	b := sel_rect(&h, 3)
	dt.drag(&h, {a.x + 1, a.y + a.h / 2}, {b.x + 400, b.y + b.h / 2})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "Para 1 has some words in it\nPara 2 has some words in it\nPara 3 has some words in it")
}

@(test)
select_word_in_rich_span :: proc(t: ^testing.T) {
	s := Sel_App {
		count = 10,
	}
	h: dt.Harness
	dt.start(&h, sel_app, &s)
	defer dt.stop(&h)
	a := sel_rect(&h, 2)
	dt.double_click(&h, {a.x + 14 * 0.6 * 8.5, a.y + a.h / 2})
	dt.key(&h, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&h), "has")
}

@(test)
select_copy_includes_skipped_rows :: proc(t: ^testing.T) {
	s := Sel_App {
		count = 600,
	}
	h: dt.Harness
	dt.start(&h, sel_app, &s)
	defer dt.stop(&h)
	a := sel_rect(&h, 0)
	dt.click(&h, {a.x + 1, a.y + a.h / 2})
	area := dt.find(&h, .Scroll_Area, "Doc")
	dt.wheel(&h, dt.center(area), {0, -20000})
	dt.advance(&h, 0.1)
	testing.expect(t, doui.culled_count(&h.ui) > 100, "rows skipped while scrolled")
	k := 0
	for j in 0 ..< 600 {
		if dt.has(&h, .Static_Text, sel_line(j)) && sel_rect(&h, j).y > area.rect.y + 20 {
			k = j
			break
		}
	}
	testing.expect(t, k > 300, "scrolled far")
	b := sel_rect(&h, k)
	h.time += 0.6
	doui.input_pointer_move(&h.ui, {b.x + 20, b.y + b.h / 2})
	dt.frame(&h)
	h.ui.mods = {.Shift}
	dt.press(&h, {b.x + 20, b.y + b.h / 2})
	dt.release(&h, {b.x + 20, b.y + b.h / 2})
	h.ui.mods = {}
	dt.key(&h, .C, {.Cmd})
	got := dt.clipboard(&h)
	testing.expect_value(t, strings.count(got, "\n"), k)
	testing.expect(t, strings.contains(got, sel_line(150)), "middle row copied")
	testing.expect(t, doui.culled_count(&h.ui) > 100, "skipping resumes after copy")
}

@(test)
select_all_copies_everything :: proc(t: ^testing.T) {
	s := Sel_App {
		count = 400,
	}
	h: dt.Harness
	dt.start(&h, sel_app, &s)
	defer dt.stop(&h)
	a := sel_rect(&h, 0)
	dt.click(&h, {a.x + 1, a.y + a.h / 2})
	dt.key(&h, .A, {.Cmd})
	dt.key(&h, .C, {.Cmd})
	got := dt.clipboard(&h)
	testing.expect(t, strings.has_prefix(got, sel_line(0)), "starts at first row")
	testing.expect(t, strings.has_suffix(got, sel_line(399)), "ends at last row")
	testing.expect_value(t, strings.count(got, "\n"), 399)
}
