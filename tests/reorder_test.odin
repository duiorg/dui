package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

Ro_App :: struct {
	items:   [dynamic]string,
	result:  doui.Reorder,
	custom:  bool,
	moves:   int,
	preview: string,
	options: doui.Reorder_Options,
}

ro_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Ro_App)(data)
	if doui.column(ui, {padding = doui.all(20), width = doui.fixed(300)}) {
		if doui.reorder(
			ui,
			&state.result,
			{gap = 4, width = doui.grow(), role = .Group, label = "Pages"},
			state.options,
		) {
			for item, item_idx in state.items {
				doui.scope(ui, item)
				if doui.reorder_item(
					ui,
					item_idx,
					{width = doui.grow(), height = doui.fixed(30), fill = ui.theme.muted, role = .Group, label = item},
				) {
					doui.text(ui, item)
				}
			}
		}
		if state.result.moved {
			moved := state.items[state.result.from]
			ordered_remove(&state.items, state.result.from)
			inject_at(&state.items, state.result.to, moved)
			state.moves += 1
		}
	}

	if state.custom {
		if doui.drag_preview(ui, {fill = ui.theme.bg, radius = 6, role = .Group, label = "Preview"}) {
			if drag, ok := doui.dragging(ui, doui.Reorder_Drag); ok {
				state.preview = state.items[drag.index]
				doui.text(ui, state.items[drag.index])
			}
		}
	}
}

ro_setup :: proc(harness: ^dt.Harness, state: ^Ro_App) {
	append(&state.items, "one", "two", "three", "four")
	dt.start(harness, ro_app, state)
}

ro_text_count :: proc(harness: ^dt.Harness, text: string) -> int {
	count := 0
	for command in harness.out.commands {
		if command.kind == .Text && command.text == text {
			count += 1
		}
	}
	return count
}

@(test)
reorder_opens_gap_and_moves :: proc(t: ^testing.T) {
	state: Ro_App
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	one := dt.find(&harness, .Group, "one")
	two := dt.find(&harness, .Group, "two")
	three := dt.find(&harness, .Group, "three")
	four := dt.find(&harness, .Group, "four")

	harness.time += 1
	dt.move(&harness, dt.center(one))
	dt.press(&harness, dt.center(one))
	dt.move(&harness, dt.center(one) + {0, 20})
	dt.move(&harness, dt.center(three) + {40, 0})
	testing.expect_value(t, state.result.dragging, 0)
	testing.expect_value(t, state.result.insert, 2)
	testing.expect_value(t, dt.find(&harness, .Group, "two").rect.y, one.rect.y)
	testing.expect_value(t, dt.find(&harness, .Group, "three").rect.y, two.rect.y)
	testing.expect_value(t, dt.find(&harness, .Group, "four").rect.y, four.rect.y)
	testing.expect_value(t, ro_text_count(&harness, "one"), 1)

	preview := doui.drag_preview_rect(&harness.ui)
	testing.expect_value(t, preview.x, one.rect.x)
	testing.expect_value(t, preview.y, three.rect.y)

	dt.move(&harness, {dt.center(one).x, 2000})
	testing.expect_value(t, state.result.insert, 3)
	list := dt.find(&harness, .Group, "Pages")
	clamped := doui.drag_preview_rect(&harness.ui)
	testing.expect_value(t, clamped.y + clamped.h, list.rect.y + list.rect.h)

	dt.move(&harness, dt.center(three))
	dt.release(&harness, dt.center(three))
	testing.expect_value(t, state.moves, 1)
	testing.expect_value(t, state.items[0], "two")
	testing.expect_value(t, state.items[1], "three")
	testing.expect_value(t, state.items[2], "one")
	testing.expect_value(t, state.items[3], "four")
	testing.expect_value(t, state.result.dragging, -1)
	testing.expect_value(t, dt.find(&harness, .Group, "one").rect.y, three.rect.y)

	harness.time += 1
	four = dt.find(&harness, .Group, "four")
	dt.move(&harness, dt.center(four))
	dt.press(&harness, dt.center(four))
	dt.move(&harness, dt.center(four) - {0, 20})
	dt.move(&harness, dt.center(dt.find(&harness, .Group, "two")))
	testing.expect_value(t, state.result.insert, 0)
	dt.key(&harness, .Escape)
	dt.release(&harness, dt.center(four))
	testing.expect_value(t, state.moves, 1)
	testing.expect_value(t, state.items[3], "four")
}

@(test)
reorder_custom_preview :: proc(t: ^testing.T) {
	state := Ro_App {
		custom = true,
	}
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	two := dt.find(&harness, .Group, "two")
	harness.time += 1
	dt.move(&harness, dt.center(two))
	dt.press(&harness, dt.center(two))
	dt.move(&harness, dt.center(two) + {30, 25})

	testing.expect(t, !dt.has(&harness, .Group, "Preview"), "preview hidden from a11y")
	testing.expect_value(t, state.preview, "two")
	testing.expect_value(t, ro_text_count(&harness, "two"), 1)

	found := false
	for command in harness.out.commands {
		if command.kind == .Shadow {
			found = true
		}
	}
	testing.expect(t, found, "lifted preview has a shadow")

	dt.release(&harness, dt.center(two) + {30, 25})
	testing.expect_value(t, state.items[2], "two")
	testing.expect_value(t, ro_text_count(&harness, "two"), 1)
}

@(test)
reorder_drop_settles :: proc(t: ^testing.T) {
	state: Ro_App
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	harness.ui.theme.motion = 1
	one := dt.find(&harness, .Group, "one")
	four := dt.find(&harness, .Group, "four")
	harness.time += 1
	dt.move(&harness, dt.center(one))
	dt.press(&harness, dt.center(one))
	dt.move(&harness, dt.center(one) + {0, 20})
	three := dt.find(&harness, .Group, "three")
	dt.move(&harness, dt.center(three) + {0, 20})
	dt.advance(&harness, 1)
	dt.release(&harness, dt.center(three) + {0, 20})
	testing.expect_value(t, state.items[3], "one")

	dt.advance(&harness, 0.016)
	moving := dt.find(&harness, .Group, "one").rect.y
	testing.expect(t, moving > three.rect.y && moving < four.rect.y, "starts where it was dropped")
	dt.advance(&harness, 1)
	testing.expect_value(t, dt.find(&harness, .Group, "one").rect.y, four.rect.y)
}

@(test)
reorder_threshold :: proc(t: ^testing.T) {
	state := Ro_App {
		options = {threshold = 6},
	}
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	two := dt.center(dt.find(&harness, .Group, "two"))
	harness.time += 1
	dt.move(&harness, two)
	dt.press(&harness, two)
	dt.move(&harness, two + {0, 5})
	testing.expect_value(t, state.result.dragging, -1)
	dt.move(&harness, two + {0, 7})
	testing.expect_value(t, state.result.dragging, 1)
	dt.release(&harness, two + {0, 7})
}

@(test)
reorder_free_preview :: proc(t: ^testing.T) {
	state := Ro_App {
		options = {free = true},
	}
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	one := dt.find(&harness, .Group, "one")
	list := dt.find(&harness, .Group, "Pages")
	harness.time += 1
	dt.move(&harness, dt.center(one))
	dt.press(&harness, dt.center(one))
	dt.move(&harness, dt.center(one) + {0, 20})
	dt.move(&harness, dt.center(one) + {300, 400})
	preview := doui.drag_preview_rect(&harness.ui)
	testing.expect_value(t, preview.x, one.rect.x + 300)
	testing.expect_value(t, preview.y, one.rect.y + 400)
	testing.expect(t, preview.y > list.rect.y + list.rect.h, "preview leaves the list")
	testing.expect_value(t, state.result.insert, 3)

	dt.move(&harness, dt.center(dt.find(&harness, .Group, "three")))
	dt.release(&harness, dt.center(dt.find(&harness, .Group, "three")))
	testing.expect_value(t, state.moves, 1)
	testing.expect_value(t, state.items[2], "one")
}

@(test)
reorder_cancel_outside :: proc(t: ^testing.T) {
	state := Ro_App {
		options = {free = true, cancel_outside = true},
	}
	harness: dt.Harness
	ro_setup(&harness, &state)
	defer {
		dt.stop(&harness)
		delete(state.items)
	}

	one := dt.find(&harness, .Group, "one")
	two := dt.find(&harness, .Group, "two")
	harness.time += 1
	dt.move(&harness, dt.center(one))
	dt.press(&harness, dt.center(one))
	dt.move(&harness, dt.center(one) + {0, 20})
	three := dt.find(&harness, .Group, "three")
	dt.move(&harness, dt.center(three))
	testing.expect_value(t, state.result.insert, 2)

	dt.move(&harness, {dt.center(three).x, 500})
	testing.expect_value(t, state.result.insert, 0)
	testing.expect_value(t, dt.find(&harness, .Group, "two").rect.y, two.rect.y)
	dt.release(&harness, {dt.center(three).x, 500})
	testing.expect_value(t, state.moves, 0)
	testing.expect_value(t, state.items[0], "one")
	testing.expect_value(t, state.result.dragging, -1)

	harness.time += 1
	dt.move(&harness, dt.center(one))
	dt.press(&harness, dt.center(one))
	dt.move(&harness, dt.center(one) + {0, 20})
	dt.move(&harness, dt.center(three))
	dt.release(&harness, dt.center(three))
	testing.expect_value(t, state.moves, 1)
	testing.expect_value(t, state.items[2], "one")
}
