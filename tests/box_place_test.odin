package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

Anchor_App :: struct {
	ids: [4]dui.Id,
}

anchor_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Anchor_App)(data)
	if dui.box(ui, {width = dui.fixed(400), height = dui.fixed(300)}) {
		if dui.box(
			ui,
			{
				position = .Absolute,
				anchor = {1, 0},
				pivot = {1, 0},
				offset = {-8, 8},
				padding = dui.all(5),
			},
		) {
			state.ids[0] = dui.current_id(ui)
			_ = dui.leaf(ui, {width = dui.fixed(50), height = dui.fixed(20)})
		}
		if dui.box(
			ui,
			{position = .Absolute, anchor = {0.5, 1}, pivot = {0.5, 1}, offset = {0, -10}},
		) {
			state.ids[1] = dui.current_id(ui)
			_ = dui.leaf(ui, {width = dui.fixed(100), height = dui.fixed(40)})
		}
		if dui.box(ui, {position = .Absolute, anchor = {0.5, 0.5}, pivot = {0.5, 0.5}}) {
			state.ids[2] = dui.current_id(ui)
			_ = dui.leaf(ui, {width = dui.fixed(60), height = dui.fixed(30)})
		}
		if dui.box(ui, {position = .Absolute, offset = {12, 14}}) {
			state.ids[3] = dui.current_id(ui)
			_ = dui.leaf(ui, {width = dui.fixed(10), height = dui.fixed(10)})
		}
	}
}

@(test)
absolute_boxes_anchor_to_parent_edges :: proc(t: ^testing.T) {
	state: Anchor_App
	harness: dt.Harness
	dt.start(&harness, anchor_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(
		t,
		dui.rect_of(&harness.ui, state.ids[0]),
		dui.Rect{400 - 8 - 60, 8, 60, 30},
	)
	testing.expect_value(
		t,
		dui.rect_of(&harness.ui, state.ids[1]),
		dui.Rect{150, 300 - 10 - 40, 100, 40},
	)
	testing.expect_value(t, dui.rect_of(&harness.ui, state.ids[2]), dui.Rect{170, 135, 60, 30})
	testing.expect_value(t, dui.rect_of(&harness.ui, state.ids[3]), dui.Rect{12, 14, 10, 10})
}

Block_App :: struct {
	block:   bool,
	clicks:  int,
	wheel:   dui.Vec2,
	pressed: int,
}

block_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Block_App)(data)
	if dui.box(ui, {width = dui.fixed(400), height = dui.fixed(300)}) {
		canvas := dui.region(ui, {width = dui.grow(), height = dui.grow()})
		state.wheel += canvas.wheel
		if canvas.went_down[.Left] {
			state.pressed += 1
		}
		if dui.box(ui, {position = .Absolute, offset = {10, 100}}) {
			if dui.button(ui, "Under").clicked {
				state.clicks += 1
			}
		}
		_ = dui.leaf(
			ui,
			{
				position = .Absolute,
				width = dui.fixed(200),
				height = dui.fixed(200),
				block_pointer = state.block,
			},
		)
	}
}

@(test)
block_pointer_stops_clicks_and_wheel :: proc(t: ^testing.T) {
	state: Block_App
	harness: dt.Harness
	dt.start(&harness, block_app, &state)
	defer dt.stop(&harness)

	dt.click(&harness, {150, 30})
	dt.wheel(&harness, {150, 30}, {0, -5})
	testing.expect_value(t, state.pressed, 1)
	testing.expect(t, state.wheel != {}, "wheel reaches the canvas through a plain box")

	under := dt.find(&harness, .Button, "Under")
	dt.click(&harness, dt.center(under))
	testing.expect_value(t, state.clicks, 1)

	state = {
		block = true,
	}
	dt.frame(&harness)
	dt.click(&harness, {150, 30})
	dt.wheel(&harness, {150, 30}, {0, -5})
	testing.expect_value(t, state.pressed, 0)
	testing.expect_value(t, state.wheel, dui.Vec2{})

	under = dt.find(&harness, .Button, "Under")
	dt.click(&harness, dt.center(under))
	testing.expect_value(t, state.clicks, 0)
	testing.expect_value(t, harness.ui.focus, dui.Id(0))
}
