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

svg_app :: proc(ui: ^dui.UI, data: rawptr) {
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
		if command.kind == .Svg do append(&found, command)
	}
	testing.expect_value(t, len(found), 1, loc)
	if len(found) == 0 do return {}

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

// The top left and bottom right pixels of an svg decoded with image_decode.
@(private)
svg_decoded_corners :: proc(decoded: dui.Decoded) -> (first, last: [4]u8) {
	end := int(decoded.w) * int(decoded.h) * 4
	copy(first[:], decoded.pixels[:4])
	copy(last[:], decoded.pixels[end - 4:end])
	return first, last
}

@(test)
svg_file_decodes :: proc(t: ^testing.T) {
	RED :: [4]u8{255, 0, 0, 255}
	BLACK :: [4]u8{0, 0, 0, 255}
	// All 40 by 20, red on the left and currentColor on the right.
	SHAPES :: `<rect width="20" height="20" fill="#f00"/><rect x="20" width="20" height="20" fill="currentColor"/></svg>`
	ROOT :: `<svg xmlns="http://www.w3.org/2000/svg" `
	files := []string {
		`<?xml version="1.0" encoding="UTF-8"?>` + "\n" + ROOT + `viewBox="0 0 40 20">` + SHAPES,
		"\ufeff" + ROOT + `viewBox="0 0 40 20">` + SHAPES,
		"\n<!-- by <b>hand</b> -->\n<!DOCTYPE svg>" +
		ROOT +
		`width="40px" height="20px">` +
		SHAPES,
		ROOT + "\n\twidth='40'\n\theight='20'\n\tviewBox='0 0 40 20'>" + SHAPES,
	}
	for file in files {
		bytes := transmute([]u8)file
		size, density, probed := dui.image_probe(bytes)
		testing.expect(t, probed, file)
		testing.expect_value(t, size, [2]i32{40, 20})
		testing.expect_value(t, density, 1)

		decoded, ok := dui.image_decode(bytes, allocator = context.temp_allocator)
		testing.expect(t, ok, file)
		if !ok do continue

		testing.expect_value(t, [2]i32{decoded.w, decoded.h}, [2]i32{40, 20})
		testing.expect_value(t, decoded.size, [2]i32{40, 20})
		testing.expect_value(t, decoded.levels, 1)
		testing.expect_value(t, len(decoded.pixels), 40 * 20 * 4)
		first, last := svg_decoded_corners(decoded)
		testing.expect_value(t, first, RED)
		testing.expect_value(t, last, BLACK)
	}
}

@(test)
svg_file_scales_to_max_px :: proc(t: ^testing.T) {
	bytes := transmute([]u8)string(
		`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 20"><rect width="40" height="20"/></svg>`,
	)
	for longest in ([]i32{10, 160}) {
		decoded, ok := dui.image_decode(bytes, int(longest), true, context.temp_allocator)
		testing.expect(t, ok)
		if !ok do continue

		testing.expect_value(t, [2]i32{decoded.w, decoded.h}, [2]i32{longest, longest / 2})
		testing.expect_value(t, decoded.size, [2]i32{40, 20})
		testing.expect(t, decoded.levels > 1)
	}
}

// Thin, so that the test itself stays small: only the longest side is over the cap.
@(test)
svg_file_size_capped :: proc(t: ^testing.T) {
	thin := transmute([]u8)string(
		`<svg xmlns="http://www.w3.org/2000/svg" width="32768" height="8"><rect width="32768" height="8"/></svg>`,
	)
	size, _, probed := dui.image_probe(thin)
	testing.expect(t, probed)
	testing.expect_value(t, size, [2]i32{32768, 8})
	for max_px in ([]int{0, 100_000}) {
		decoded, ok := dui.image_decode(thin, max_px, allocator = context.temp_allocator)
		testing.expect(t, ok)
		testing.expect_value(t, [2]i32{decoded.w, decoded.h}, [2]i32{8192, 2})
		testing.expect_value(t, decoded.size, [2]i32{32768, 8})
	}

	// Past what an i32 holds, the size still comes out as one.
	endless := transmute([]u8)string(
		`<svg xmlns="http://www.w3.org/2000/svg" width="1e30" height="1"/>`,
	)
	size, _, probed = dui.image_probe(endless)
	testing.expect(t, probed)
	testing.expect_value(t, size, [2]i32{1 << 24, 1})
}

@(test)
svg_file_needs_markup_first :: proc(t: ^testing.T) {
	files := []string{"\x89PNG\r\n" + SVG_SIZED, `<html><svg width="10" height="10"/></html>`, ""}
	for file in files {
		_, _, probed := dui.image_probe(transmute([]u8)file)
		testing.expect(t, !probed, file)
		_, ok := dui.image_decode(transmute([]u8)file, allocator = context.temp_allocator)
		testing.expect(t, !ok, file)
	}
}
