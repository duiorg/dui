package dui_tests

import dui "../dui"
import dt "../dui/testing"
import "core:testing"

SVG_SIZED :: `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="16" viewBox="0 0 12 8" stroke-width="2"><path d="M0 0h12v8z"/></svg>`
SVG_VIEW_BOX :: `<?xml version="1.0"?><!-- icon --><svg viewBox="0 0 40 20" fill="currentColor"><rect width="40" height="20"/></svg>`

Svg_App :: struct {
	markup:  string,
	options: dui.Svg_Options,
	text:    dui.Color,
}

svg_app :: proc(ui: ^dui.Context, data: rawptr) {
	state := (^Svg_App)(data)
	if dui.column(ui, {padding = dui.all(20), text = {color = state.text}}) {
		dui.svg(ui, state.markup, state.options)
	}
}

@(private)
svg_one :: proc(t: ^testing.T, harness: ^dt.Harness, loc := #caller_location) -> dui.Command {
	found: [dynamic]dui.Command
	found.allocator = context.temp_allocator
	for command in harness.out.commands {
		if command.kind == .Svg {
			append(&found, command)
		}
	}
	testing.expect_value(t, len(found), 1, loc)
	if len(found) == 0 {
		return {}
	}
	return found[0]
}

@(test)
svg_size_parses_root :: proc(t: ^testing.T) {
	size, ok := dui.svg_size(SVG_SIZED)
	testing.expect(t, ok)
	testing.expect_value(t, size, dui.Vec2{24, 16})

	size, ok = dui.svg_size(SVG_VIEW_BOX)
	testing.expect(t, ok)
	testing.expect_value(t, size, dui.Vec2{40, 20})

	size, ok = dui.svg_size(`<svg width="10px" viewBox="0,0,20,40"/>`)
	testing.expect(t, ok)
	testing.expect_value(t, size, dui.Vec2{10, 20})

	_, ok = dui.svg_size(`<html><svg width="10" height="10"/></html>`)
	testing.expect(t, !ok)
}

@(test)
svg_intrinsic_from_width_height :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_SIZED,
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	command := svg_one(t, &harness)
	testing.expect_value(t, command.rect, dui.Rect{20, 20, 24, 16})
	testing.expect_value(t, command.text, SVG_SIZED)
}

@(test)
svg_intrinsic_from_view_box :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_VIEW_BOX,
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	command := svg_one(t, &harness)
	testing.expect_value(t, command.rect, dui.Rect{20, 20, 40, 20})
}

@(test)
svg_one_side_keeps_aspect :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_VIEW_BOX,
		options = {width = dui.fixed(80)},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, svg_one(t, &harness).rect, dui.Rect{20, 20, 80, 40})

	state.options = {
		height = dui.fixed(10),
	}
	dt.frame(&harness)
	testing.expect_value(t, svg_one(t, &harness).rect, dui.Rect{20, 20, 20, 10})
}

@(test)
svg_fixed_box_contains :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_VIEW_BOX,
		options = {width = dui.fixed(40), height = dui.fixed(40)},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, svg_one(t, &harness).rect, dui.Rect{20, 30, 40, 20})
}

@(test)
svg_color_option :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_SIZED,
		options = {color = {200, 10, 20, 255}},
		text = {1, 2, 3, 255},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	command := svg_one(t, &harness)
	testing.expect_value(t, command.color, dui.Color{200, 10, 20, 255})
	testing.expect_value(t, command.opacity, 1)

	last_hash := harness.ui.last_hash
	state.options.color = {0, 10, 20, 255}
	dt.frame(&harness)
	testing.expect(t, harness.out.changed, "a new color repaints")
	testing.expect(t, harness.ui.last_hash != last_hash, "color is hashed")
}

@(test)
svg_color_follows_text :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_SIZED,
		text   = {1, 2, 3, 255},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	testing.expect_value(t, svg_one(t, &harness).color, dui.Color{1, 2, 3, 255})
}

@(test)
svg_markup_change_repaints :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_SIZED,
		options = {width = dui.fixed(24), height = dui.fixed(16)},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	state.markup = `<svg width="24" height="16"><circle r="4"/></svg>`
	dt.frame(&harness)
	testing.expect(t, harness.out.changed, "new markup repaints")
	testing.expect_value(t, svg_one(t, &harness).text, state.markup)
}

@(test)
svg_alt_label :: proc(t: ^testing.T) {
	state := Svg_App {
		markup = SVG_SIZED,
		options = {alt = "Search"},
	}
	harness: dt.Harness
	dt.start(&harness, svg_app, &state)
	defer dt.stop(&harness)

	node := dt.find(&harness, .Image, "Search")
	testing.expect_value(t, node.rect, dui.Rect{20, 20, 24, 16})

	state.options.alt = ""
	dt.frame(&harness)
	for a11y_node in harness.out.a11y {
		testing.expect(t, a11y_node.role != .Image, "decorative without alt")
	}
}
