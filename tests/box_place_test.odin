package doui_tests

import doui "../doui"
import dt "../doui/testing"
import "core:testing"

Anchor_App :: struct {
	ids: [4]doui.Id,
}

anchor_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Anchor_App)(data)
	if doui.box(ui, {width = doui.fixed(400), height = doui.fixed(300)}) {
		if doui.box(
			ui,
			{position = .Absolute, anchor = {1, 0}, pivot = {1, 0}, offset = {-8, 8}, padding = doui.all(5)},
		) {
			state.ids[0] = doui.current_id(ui)
			_ = doui.leaf(ui, {width = doui.fixed(50), height = doui.fixed(20)})
		}
		if doui.box(ui, {position = .Absolute, anchor = {0.5, 1}, pivot = {0.5, 1}, offset = {0, -10}}) {
			state.ids[1] = doui.current_id(ui)
			_ = doui.leaf(ui, {width = doui.fixed(100), height = doui.fixed(40)})
		}
		if doui.box(ui, {position = .Absolute, anchor = {0.5, 0.5}, pivot = {0.5, 0.5}}) {
			state.ids[2] = doui.current_id(ui)
			_ = doui.leaf(ui, {width = doui.fixed(60), height = doui.fixed(30)})
		}
		if doui.box(ui, {position = .Absolute, offset = {12, 14}}) {
			state.ids[3] = doui.current_id(ui)
			_ = doui.leaf(ui, {width = doui.fixed(10), height = doui.fixed(10)})
		}
	}
}

@(test)
absolute_boxes_anchor_to_parent_edges :: proc(t: ^testing.T) {
	state: Anchor_App
	h: dt.Harness
	dt.start(&h, anchor_app, &state)
	defer dt.stop(&h)

	testing.expect_value(t, doui.rect_of(&h.ui, state.ids[0]), doui.Rect{400 - 8 - 60, 8, 60, 30})
	testing.expect_value(t, doui.rect_of(&h.ui, state.ids[1]), doui.Rect{150, 300 - 10 - 40, 100, 40})
	testing.expect_value(t, doui.rect_of(&h.ui, state.ids[2]), doui.Rect{170, 135, 60, 30})
	testing.expect_value(t, doui.rect_of(&h.ui, state.ids[3]), doui.Rect{12, 14, 10, 10})
}

Block_App :: struct {
	block:   bool,
	clicks:  int,
	wheel:   doui.Vec2,
	pressed: int,
}

block_app :: proc(ui: ^doui.Context, data: rawptr) {
	state := (^Block_App)(data)
	if doui.box(ui, {width = doui.fixed(400), height = doui.fixed(300)}) {
		canvas := doui.region(ui, {width = doui.grow(), height = doui.grow()})
		state.wheel += canvas.wheel
		if canvas.went_down[.Left] {
			state.pressed += 1
		}
		if doui.box(ui, {position = .Absolute, offset = {10, 100}}) {
			if doui.button(ui, "Under").clicked {
				state.clicks += 1
			}
		}
		_ = doui.leaf(
			ui,
			{position = .Absolute, width = doui.fixed(200), height = doui.fixed(200), block_pointer = state.block},
		)
	}
}

@(test)
block_pointer_stops_clicks_and_wheel :: proc(t: ^testing.T) {
	state: Block_App
	h: dt.Harness
	dt.start(&h, block_app, &state)
	defer dt.stop(&h)

	dt.click(&h, {150, 30})
	dt.wheel(&h, {150, 30}, {0, -5})
	testing.expect_value(t, state.pressed, 1)
	testing.expect(t, state.wheel != {}, "wheel reaches the canvas through a plain box")
	dt.click(&h, dt.center(dt.find(&h, .Button, "Under")))
	testing.expect_value(t, state.clicks, 1)

	state = {
		block = true,
	}
	dt.frame(&h)
	dt.click(&h, {150, 30})
	dt.wheel(&h, {150, 30}, {0, -5})
	testing.expect_value(t, state.pressed, 0)
	testing.expect_value(t, state.wheel, doui.Vec2{})

	dt.click(&h, dt.center(dt.find(&h, .Button, "Under")))
	testing.expect_value(t, state.clicks, 0)
	testing.expect_value(t, h.ui.focus, doui.Id(0))
}
