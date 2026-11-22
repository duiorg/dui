package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:fmt"
import "core:testing"

Merge_App :: struct {
	off:       bool,
	scroll_id: doui.Id,
}

merge_height :: proc(item_idx: int) -> f32 {
	return f32(10 + (item_idx * 13) % 40)
}

merge_width :: proc(item_idx: int) -> f32 {
	return f32(40 + (item_idx * 29) % 120)
}

merge_item :: proc(ui: ^doui.Context, section: string, item_idx: int, box: doui.Box) {
	item_box := box
	item_box.key = u64(item_idx)
	item_box.role = .Group
	item_box.label = fmt.tprintf("%s %d", section, item_idx)
	if doui.column(ui, item_box) {
		doui.leaf(
			ui,
			{
				key = u64(item_idx),
				width = doui.fixed(merge_width(item_idx)),
				height = doui.fixed(merge_height(item_idx)),
			},
		)
	}
}

GRID_COLUMNS := [3]doui.Size{{kind = .Fit}, {kind = .Fit}, {kind = .Fit}}

merge_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Merge_App)(data)
	ui.cull_disabled = state.off
	if doui.scroll(ui, {width = doui.grow(), height = doui.fixed(400), role = .Scroll_Area, label = "Doc"}) {
		state.scroll_id = doui.current_id(ui)
		if doui.column(ui, {width = doui.grow(), gap = 4}) {
			for item_idx in 0 ..< 300 {
				if item_idx % 3 == 0 {
					merge_item(ui, "Top", item_idx, {width = doui.grow()})
				} else {
					merge_item(ui, "Top", item_idx, {padding = doui.all(2)})
				}
			}

			if doui.grid(ui, {columns = GRID_COLUMNS[:], gap = 3, row_gap = 1}) {
				for cell_idx in 0 ..< 1500 {
					merge_item(ui, "Cell", cell_idx, {align = .Stretch})
				}
			}

			for item_idx in 0 ..< 300 {
				merge_item(ui, "Bottom", item_idx, {width = doui.grow()})
			}
		}
	}
}

@(test)
cull_merge_matches_full_layout :: proc(t: ^testing.T) {
	culled_state := Merge_App{}
	full_state := Merge_App {
		off = true,
	}

	culled_harness, full_harness: dt.Harness
	dt.start(&culled_harness, merge_app, &culled_state)
	dt.start(&full_harness, merge_app, &full_state)
	defer {
		dt.stop(&culled_harness)
		dt.stop(&full_harness)
	}

	offsets := []f32{0, 3000, 9000, 4000, 15000, 20000, 1000, 12000, 30000, 0, 15000, 20000}
	for offset, step_idx in offsets {
		for harness in ([]^dt.Harness{&culled_harness, &full_harness}) {
			resize_step := step_idx == 10
			if resize_step {
				harness.size = {420, 600}
			}

			state := (^Merge_App)(harness.data)
			scroll_state := doui.scroll_state(&harness.ui, state.scroll_id)
			scroll_state.offset.y = offset
			dt.advance(harness, 0.05)
			dt.advance(harness, 0.05)
		}

		culled_scroll := doui.scroll_state(&culled_harness.ui, culled_state.scroll_id)
		full_scroll := doui.scroll_state(&full_harness.ui, full_state.scroll_id)
		testing.expectf(
			t,
			abs(culled_scroll.content.y - full_scroll.content.y) < 1,
			"offset %v: content %v vs %v",
			offset,
			culled_scroll.content.y,
			full_scroll.content.y,
		)
		testing.expectf(
			t,
			len(culled_harness.ui.nodes) < 400,
			"offset %v: %d nodes",
			offset,
			len(culled_harness.ui.nodes),
		)

		for node in full_harness.out.a11y {
			if node.role != .Group {
				continue
			}
			culled_node, found := doui.a11y_find(culled_harness.out.a11y, .Group, node.label)
			both_visible := found && culled_node.rect.h > 0 && node.rect.h > 0
			if !both_visible {
				continue
			}
			testing.expectf(
				t,
				culled_node.rect == node.rect,
				"offset %v: %q at %v vs %v",
				offset,
				node.label,
				culled_node.rect,
				node.rect,
			)
		}
	}
}
