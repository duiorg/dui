package dui_tests

import dui "../dui"
import dt "../dui/testing"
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

cull_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Cull_App)(data)
	ui.cull_disabled = state.off
	if dui.scroll(
		ui,
		{width = dui.grow(), height = dui.fixed(300), role = .Scroll_Area, label = "List"},
	) {
		for row_idx in 0 ..< state.count {
			if dui.column(ui, {key = u64(row_idx), width = dui.grow(), padding = dui.all(4)}) {
				if state.buttons {
					dui.button(ui, fmt.tprintf("Btn %d", row_idx), {key = u64(row_idx)})
				} else {
					dui.text(
						ui,
						fmt.tprintf(
							"Item %d says something long enough to wrap when the window gets narrow",
							row_idx,
						),
						{key = u64(row_idx), width = dui.grow()},
					)
				}

				if row_idx == 3 {
					mark := dui.state(ui, Cull_Mark)
					if mark.v == 0 {
						state.next += 1
						mark.v = state.next
					}
					state.mark = mark.v
				}
			}
		}
	}
}

cull_item :: proc(harness: ^dt.Harness, row_idx: int) -> dui.A11y_Node {
	label := fmt.tprintf(
		"Item %d says something long enough to wrap when the window gets narrow",
		row_idx,
	)
	return dt.find(harness, .Static_Text, label)
}

@(test)
cull_skips_offscreen :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 400,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	testing.expect(t, dui.culled_count(&harness.ui) > 300, "most rows skipped")
	testing.expect(
		t,
		len(harness.ui.nodes) < state.count + 100,
		"skipped rows are single placeholder nodes",
	)

	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -6000})
	culled_item := cull_item(&harness, 230)

	state.off = true
	dt.advance(&harness, 0.1)
	testing.expect_value(t, dui.culled_count(&harness.ui), 0)

	full_item := cull_item(&harness, 230)
	testing.expect_value(t, culled_item.rect, full_item.rect)
}

@(test)
cull_keeps_state :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 400,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	first := state.mark
	area := dt.find(&harness, .Scroll_Area, "List")
	dt.wheel(&harness, dt.center(area), {0, -8000})
	dt.advance(&harness, 0.5)
	dt.wheel(&harness, dt.center(area), {0, 100000})

	testing.expect_value(t, state.mark, first)
	testing.expect_value(t, state.next, 1)
}

// A resize unculls the rows to measure them at the new width; the same frame culls the far ones
// again, so the next frame (a pointer move that needs none) shows the same tree.
@(test)
cull_resize_settles_in_its_frame :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 100,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	harness.size = {1200, 800}
	dt.frame(&harness)
	settled := len(harness.out.a11y)
	dt.frame(&harness)
	testing.expect(t, !harness.out.a11y_changed, "the tree settled in the resize frame")
	testing.expect_value(t, len(harness.out.a11y), settled)
	testing.expect(t, dui.culled_count(&harness.ui) > 0, "far rows culled again")
}

@(test)
cull_resize_matches_full_layout :: proc(t: ^testing.T) {
	culled_state := Cull_App {
		count = 300,
	}
	full_state := Cull_App {
		count = 300,
		off   = true,
	}

	culled_harness, full_harness: dt.Harness
	dt.start(&culled_harness, cull_app, &culled_state)
	dt.start(&full_harness, cull_app, &full_state)
	defer {
		dt.stop(&culled_harness)
		dt.stop(&full_harness)
	}

	for harness in ([]^dt.Harness{&culled_harness, &full_harness}) {
		area := dt.find(harness, .Scroll_Area, "List")
		dt.wheel(harness, dt.center(area), {0, -5000})
		harness.size = {260, 600}
		dt.advance(harness, 0.1)
	}
	testing.expect(t, dui.culled_count(&culled_harness.ui) > 0, "still skipping after resize")

	for row_idx in 0 ..< 300 {
		label := fmt.tprintf(
			"Item %d says something long enough to wrap when the window gets narrow",
			row_idx,
		)
		if !dt.has(&full_harness, .Static_Text, label) do continue

		full_rect := cull_item(&full_harness, row_idx).rect
		if full_rect.h == 0 do continue

		testing.expect_value(t, cull_item(&culled_harness, row_idx).rect, full_rect)
		break
	}
}

@(test)
cull_tab_reaches_skipped_rows :: proc(t: ^testing.T) {
	state := Cull_App {
		count   = 200,
		buttons = true,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	dt.advance(&harness, 0.1)
	dt.click_on(&harness, .Button, "Btn 0")
	for _ in 0 ..< 40 {
		dt.key(&harness, .Tab)
	}

	focused := dt.focused(&harness)
	testing.expect_value(t, focused.label, "Btn 40")

	area := dt.find(&harness, .Scroll_Area, "List")
	focused_top_inside := focused.rect.y >= area.rect.y
	focused_bottom_inside := focused.rect.y + focused.rect.h <= area.rect.y + area.rect.h + 1
	testing.expect(
		t,
		focused.rect.h > 0 && focused_top_inside && focused_bottom_inside,
		"focused row visible",
	)
}

@(test)
cull_thumb_drag_builds_visible_rows :: proc(t: ^testing.T) {
	state := Cull_App {
		count = 2000,
	}
	harness: dt.Harness
	dt.start(&harness, cull_app, &state)
	defer dt.stop(&harness)

	area := dt.find(&harness, .Scroll_Area, "List")
	bar_x := area.rect.x + area.rect.w - 6
	dt.move(&harness, {bar_x, area.rect.y + 10})
	dt.advance(&harness, 0.2)
	dt.press(&harness, {bar_x, area.rect.y + 10})

	for step in 1 ..= 40 {
		dt.move(&harness, {bar_x, area.rect.y + 10 + f32(step) * 6})
		testing.expect_value(t, len(harness.ui.uncull), 0)
	}

	scroll := dui.scroll_state(&harness.ui, area.id)
	testing.expect(t, scroll.offset.y > 1000, "thumb drag scrolls")
	dt.release(&harness, {bar_x, area.rect.y + 250})
}
