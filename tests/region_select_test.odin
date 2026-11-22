package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:strings"
import "core:testing"

Sel_App :: struct {
	count: int,
}

sel_line :: proc(para_idx: int) -> string {
	return fmt.tprintf("Para %d has some words in it", para_idx)
}

sel_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Sel_App)(data)
	if doui.scroll(ui, {width = doui.grow(), height = doui.fixed(300), role = .Scroll_Area, label = "Doc"}) {
		if doui.column(ui, {width = doui.grow(), select_text = true}) {
			for para_idx in 0 ..< state.count {
				if doui.column(ui, {key = u64(para_idx), width = doui.grow(), padding = doui.all(4)}) {
					spans := []doui.Span {
						{text = fmt.tprintf("Para %d ", para_idx)},
						{text = "has some words", style = {weight = .Bold}},
						{text = " in it"},
					}
					doui.rich_text(ui, spans, {key = u64(para_idx), width = doui.grow()})
				}
			}
		}
	}
}

sel_rect :: proc(harness: ^dt.Harness, para_idx: int) -> doui.Rect {
	return dt.find(harness, .Static_Text, sel_line(para_idx)).rect
}

@(test)
select_drag_across_paragraphs :: proc(t: ^testing.T) {
	state := Sel_App {
		count = 50,
	}
	harness: dt.Harness
	dt.start(&harness, sel_app, &state)
	defer dt.stop(&harness)

	first := sel_rect(&harness, 1)
	last := sel_rect(&harness, 3)
	dt.drag(&harness, {first.x + 1, first.y + first.h / 2}, {last.x + 400, last.y + last.h / 2})
	dt.key(&harness, .C, {.Cmd})

	want := "Para 1 has some words in it\nPara 2 has some words in it\nPara 3 has some words in it"
	testing.expect_value(t, dt.clipboard(&harness), want)
}

@(test)
select_word_in_rich_span :: proc(t: ^testing.T) {
	state := Sel_App {
		count = 10,
	}
	harness: dt.Harness
	dt.start(&harness, sel_app, &state)
	defer dt.stop(&harness)

	para := sel_rect(&harness, 2)
	dt.double_click(&harness, {para.x + FAKE_CHAR_WIDTH * 8.5, para.y + para.h / 2})
	dt.key(&harness, .C, {.Cmd})
	testing.expect_value(t, dt.clipboard(&harness), "has")
}

@(test)
select_copy_includes_skipped_rows :: proc(t: ^testing.T) {
	state := Sel_App {
		count = 600,
	}
	harness: dt.Harness
	dt.start(&harness, sel_app, &state)
	defer dt.stop(&harness)

	first := sel_rect(&harness, 0)
	dt.click(&harness, {first.x + 1, first.y + first.h / 2})

	area := dt.find(&harness, .Scroll_Area, "Doc")
	dt.wheel(&harness, dt.center(area), {0, -20000})
	dt.advance(&harness, 0.1)
	testing.expect(t, doui.culled_count(&harness.ui) > 100, "rows skipped while scrolled")

	visible_idx := 0
	for para_idx in 0 ..< 600 {
		if !dt.has(&harness, .Static_Text, sel_line(para_idx)) {
			continue
		}
		if sel_rect(&harness, para_idx).y > area.rect.y + 20 {
			visible_idx = para_idx
			break
		}
	}
	testing.expect(t, visible_idx > 300, "scrolled far")

	visible := sel_rect(&harness, visible_idx)
	click_pos := doui.Vec2{visible.x + 20, visible.y + visible.h / 2}
	harness.time += 0.6
	doui.input_pointer_move(&harness.ui, click_pos)
	dt.frame(&harness)

	harness.ui.mods = {.Shift}
	dt.press(&harness, click_pos)
	dt.release(&harness, click_pos)
	harness.ui.mods = {}
	dt.key(&harness, .C, {.Cmd})

	copied := dt.clipboard(&harness)
	testing.expect_value(t, strings.count(copied, "\n"), visible_idx)
	testing.expect(t, strings.contains(copied, sel_line(150)), "middle row copied")
	testing.expect(t, doui.culled_count(&harness.ui) > 100, "skipping resumes after copy")
}

@(test)
select_all_copies_everything :: proc(t: ^testing.T) {
	state := Sel_App {
		count = 400,
	}
	harness: dt.Harness
	dt.start(&harness, sel_app, &state)
	defer dt.stop(&harness)

	first := sel_rect(&harness, 0)
	dt.click(&harness, {first.x + 1, first.y + first.h / 2})
	dt.key(&harness, .A, {.Cmd})
	dt.key(&harness, .C, {.Cmd})

	copied := dt.clipboard(&harness)
	testing.expect(t, strings.has_prefix(copied, sel_line(0)), "starts at first row")
	testing.expect(t, strings.has_suffix(copied, sel_line(399)), "ends at last row")
	testing.expect_value(t, strings.count(copied, "\n"), 399)
}

@(test)
select_cursor_only_over_text :: proc(t: ^testing.T) {
	state := Sel_App {
		count = 5,
	}
	harness: dt.Harness
	dt.start(&harness, sel_app, &state)
	defer dt.stop(&harness)

	para := sel_rect(&harness, 1)
	dt.move(&harness, {para.x + FAKE_CHAR_WIDTH * 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Text)

	dt.move(&harness, {para.x + para.w - 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Default)

	dt.press(&harness, {para.x + FAKE_CHAR_WIDTH * 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Text)
	dt.move(&harness, {para.x + para.w - 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Default)
	dt.release(&harness, {para.x + para.w - 2, para.y + para.h / 2})

	dt.press(&harness, {para.x + para.w - 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Default)
	dt.release(&harness, {para.x + para.w - 2, para.y + para.h / 2})
	testing.expect_value(t, harness.out.cursor, doui.Cursor.Default)
}
