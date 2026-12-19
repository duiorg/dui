package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

BS_RED :: dui.Color{255, 0, 0, 255}
BS_GREEN :: dui.Color{0, 255, 0, 255}
BS_BLUE :: dui.Color{0, 0, 255, 255}
BS_INK :: dui.Color{9, 9, 9, 255}
BS_CHILD :: dui.Color{1, 2, 3, 255}

Bs_App :: struct {
	box: dui.Box,
}

bs_app :: proc(ui: ^dui.UI, data: rawptr) {
	state := (^Bs_App)(data)
	if dui.column(ui, {padding = dui.all(20)}) {
		box := state.box
		box.width = dui.fixed(100)
		box.height = dui.fixed(60)
		box.label = "Styled"
		box.role = .Group
		if dui.box(ui, box) {
			_ = dui.leaf(ui, {width = dui.fixed(20), height = dui.fixed(20), fill = BS_CHILD})
		}
	}
}

@(private)
bs_rects :: proc(harness: ^dt.Harness) -> [dynamic]dui.Command {
	found := make([dynamic]dui.Command, context.temp_allocator)
	for command in harness.out.commands {
		if command.kind == .Rect {
			append(&found, command)
		}
	}
	return found
}

@(test)
box_gradient_command :: proc(t: ^testing.T) {
	state := Bs_App {
		box = {gradient = dui.linear_gradient(135, BS_RED, BS_BLUE), radius = 8},
	}
	harness: dt.Harness
	dt.start(&harness, bs_app, &state)
	defer dt.stop(&harness)

	rects := bs_rects(&harness)
	testing.expect_value(t, len(rects), 2)
	command := rects[0]
	testing.expect_value(t, command.rect, dui.Rect{20, 20, 100, 60})
	testing.expect_value(t, command.radius, 8)
	testing.expect(t, command.gradient != nil, "gradient attached")
	if command.gradient == nil do return

	gradient := command.gradient^
	testing.expect_value(t, gradient.angle, 135)
	testing.expect_value(t, gradient.count, 2)
	testing.expect_value(t, gradient.stops[0], dui.Gradient_Stop{0, BS_RED})
	testing.expect_value(t, gradient.stops[1], dui.Gradient_Stop{1, BS_BLUE})
	testing.expect(t, rects[1].gradient == nil, "plain child has no gradient")
}

@(test)
box_gradient_stops :: proc(t: ^testing.T) {
	gradient := dui.gradient_stops(90, {0, BS_RED}, {0.25, BS_GREEN}, {1, BS_BLUE})
	testing.expect_value(t, gradient.count, 3)
	testing.expect_value(t, gradient.stops[1], dui.Gradient_Stop{0.25, BS_GREEN})

	even := dui.linear_gradient(0, BS_RED, BS_GREEN, BS_BLUE)
	testing.expect_value(t, even.stops[1].pos, 0.5)
}

@(test)
box_gradient_on_hover :: proc(t: ^testing.T) {
	state := Bs_App {
		box = {
			gradient = dui.linear_gradient(90, BS_RED, BS_BLUE),
			hover = {gradient = dui.linear_gradient(90, BS_GREEN, BS_BLUE)},
			pressed = {fill = BS_INK},
			clickable = true,
		},
	}
	harness: dt.Harness
	dt.start(&harness, bs_app, &state)
	defer dt.stop(&harness)

	first :: proc(harness: ^dt.Harness) -> dui.Command {
		return bs_rects(harness)[0]
	}
	testing.expect_value(t, first(&harness).gradient.stops[0].color, BS_RED)

	dt.move(&harness, {50, 40})
	testing.expect_value(t, first(&harness).gradient.stops[0].color, BS_GREEN)

	dt.press(&harness, {50, 40})
	pressed := first(&harness)
	testing.expect(t, pressed.gradient == nil, "an opaque pressed fill replaces the gradient")
	testing.expect_value(t, pressed.color, BS_INK)
}

@(test)
box_border_sides_and_style :: proc(t: ^testing.T) {
	state := Bs_App {
		box = {border = BS_INK, border_sides = {bottom = 2}, border_style = .Dashed},
	}
	harness: dt.Harness
	dt.start(&harness, bs_app, &state)
	defer dt.stop(&harness)

	rects := bs_rects(&harness)
	testing.expect_value(t, len(rects), 2)
	testing.expect_value(t, rects[0].border, BS_INK)
	testing.expect_value(t, rects[0].border_sides, dui.Pad{bottom = 2})
	testing.expect_value(t, rects[0].border_style, dui.Border_Style.Dashed)
}

@(test)
box_border_above_children :: proc(t: ^testing.T) {
	state := Bs_App {
		box = {fill = BS_RED, border = BS_INK, border_width = 3, border_above = true},
	}
	harness: dt.Harness
	dt.start(&harness, bs_app, &state)
	defer dt.stop(&harness)

	fill_idx := -1
	child_idx := -1
	border_idx := -1
	for command, command_idx in harness.out.commands {
		if command.kind != .Rect do continue

		switch {
		case command.color == BS_RED:
			fill_idx = command_idx
			testing.expect_value(t, command.border.a, 0)
		case command.color == BS_CHILD:
			child_idx = command_idx
		case command.border == BS_INK:
			border_idx = command_idx
			testing.expect_value(t, command.border_width, 3)
		}
	}
	testing.expect(
		t,
		fill_idx >= 0 && child_idx > fill_idx && border_idx > child_idx,
		"fill, child, border",
	)

	state.box.border_above = false
	dt.frame(&harness)
	rects := bs_rects(&harness)
	testing.expect_value(t, len(rects), 2)
	testing.expect_value(t, rects[0].color, BS_RED)
	testing.expect_value(t, rects[0].border, BS_INK)
}

// No label or other cold field, so the box has no Node_Extra.
bs_plain_border_above_app :: proc(ui: ^dui.UI, _: rawptr) {
	box := dui.Box {
		width        = dui.fixed(100),
		height       = dui.fixed(60),
		fill         = BS_RED,
		border       = BS_INK,
		border_width = 3,
		border_above = true,
	}
	if dui.box(ui, box) {
		_ = dui.leaf(ui, {width = dui.fixed(20), height = dui.fixed(20), fill = BS_CHILD})
	}
}

@(test)
box_border_above_without_extras :: proc(t: ^testing.T) {
	harness: dt.Harness
	dt.start(&harness, bs_plain_border_above_app, nil)
	defer dt.stop(&harness)

	rects := bs_rects(&harness)
	testing.expect_value(t, len(rects), 3)
	if len(rects) != 3 do return

	testing.expect_value(t, rects[0].color, BS_RED)
	testing.expect_value(t, rects[1].color, BS_CHILD)
	testing.expect_value(t, rects[2].border, BS_INK)
}
